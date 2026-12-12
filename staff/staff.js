"use strict";

const API_BASE = "/staff-api/repairs";
const STATUSES = ["Pending", "In Progress", "Completed"];

let repairs = [];
let selectedRepairId = null;
let csrfToken = null;

async function initialiseSession() {
  const response = await fetch("/staff-api/session", {
    credentials: "same-origin"
  });

  if (response.status === 401) {
    window.location.href = "/staff/login";
    return;
  }

  if (!response.ok) {
    throw new Error("Unable to verify staff session.");
  }

  const data = await response.json();
  csrfToken = data.csrf_token;

  if (!csrfToken) {
    throw new Error("Missing session security token.");
  }

  await loadRepairs();
}

const $ = (id) => document.getElementById(id);

function setMessage(message) {
  $("message").textContent = message;
}

function statusClass(status) {
  return {
    Pending: "status-pending",
    "In Progress": "status-in-progress",
    Completed: "status-completed"
  }[status] || "";
}

function updateCounters() {
  $("totalCount").textContent = repairs.length;
  $("pendingCount").textContent =
    repairs.filter(r => r.status === "Pending").length;
  $("progressCount").textContent =
    repairs.filter(r => r.status === "In Progress").length;
  $("completedCount").textContent =
    repairs.filter(r => r.status === "Completed").length;
}

function addCell(row, value) {
  const cell = document.createElement("td");
  cell.textContent = value == null ? "" : String(value);
  row.appendChild(cell);
  return cell;
}

function renderRepairs() {
  const search = $("searchInput").value.toLowerCase().trim();
  const status = $("statusFilter").value;

  const filtered = repairs.filter(repair => {
    const matchesStatus =
      status === "All" || repair.status === status;

    const searchable = [
      repair.id,
      repair.customer_name,
      repair.bicycle_type,
      repair.service_type
    ].join(" ").toLowerCase();

    return matchesStatus && searchable.includes(search);
  });

  const tbody = $("repairsTable");
  tbody.replaceChildren();

  for (const repair of filtered) {
    const row = document.createElement("tr");

    addCell(row, repair.id);
    addCell(row, repair.customer_name);
    addCell(row, repair.bicycle_type);
    addCell(row, repair.service_type);

    const statusCell = addCell(row, "");
    const badge = document.createElement("span");
    badge.className = `status-badge ${statusClass(repair.status)}`;
    badge.textContent = repair.status;
    statusCell.appendChild(badge);

    const actionCell = addCell(row, "");
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = "View";
    button.addEventListener("click", () => showRepair(repair.id));
    actionCell.appendChild(button);

    tbody.appendChild(row);
  }

  if (filtered.length === 0) {
    const row = document.createElement("tr");
    const cell = document.createElement("td");
    cell.colSpan = 6;
    cell.textContent = "No matching repair requests.";
    row.appendChild(cell);
    tbody.appendChild(row);
  }
}

async function apiRequest(url, options = {}) {
  const response = await fetch(url, {
    credentials: "same-origin",
    cache: "no-store",
    ...options
  });

  if (response.status === 401 || response.status === 403) {
    throw new Error("Staff session is not authorised.");
  }

  if (!response.ok) {
    throw new Error(`Request failed: HTTP ${response.status}`);
  }

  return response.json();
}

async function loadRepairs() {
  setMessage("Loading repair requests...");

  try {
    const data = await apiRequest(API_BASE);

    if (!Array.isArray(data)) {
      throw new Error("Unexpected API response format.");
    }

    repairs = data;
    updateCounters();
    renderRepairs();
    setMessage(`${repairs.length} repair request(s) loaded.`);
  } catch (error) {
    setMessage(error.message);
  }
}

async function showRepair(id) {
  try {
    const repair = await apiRequest(`${API_BASE}/${id}`);

    selectedRepairId = repair.id;

    const container = $("repairInformation");
    container.replaceChildren();

    const fields = [
      ["Repair ID", repair.id],
      ["Customer", repair.customer_name],
      ["Email", repair.email],
      ["Bicycle", repair.bicycle_type],
      ["Service", repair.service_type],
      ["Description", repair.description],
      ["Created", repair.created_at],
      ["Status", repair.status]
    ];

    for (const [label, value] of fields) {
      const paragraph = document.createElement("p");
      const strong = document.createElement("strong");
      strong.textContent = `${label}: `;
      paragraph.append(strong, document.createTextNode(value ?? ""));
      container.appendChild(paragraph);
    }

    $("repairStatus").value = repair.status;
    $("repairDetails").hidden = false;
    $("repairDetails").scrollIntoView({
      behavior: "smooth",
      block: "start"
    });
  } catch (error) {
    setMessage(error.message);
  }
}

async function saveStatus() {
  if (selectedRepairId === null) return;

  const status = $("repairStatus").value;

  if (!STATUSES.includes(status)) {
    setMessage("Invalid repair status.");
    return;
  }

  const button = $("saveStatusBtn");
  button.disabled = true;

  try {
    await apiRequest(`${API_BASE}/${selectedRepairId}`, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": csrfToken
      },
      body: JSON.stringify({status})
    });

    setMessage("Repair status updated successfully.");
    await loadRepairs();
    await showRepair(selectedRepairId);
  } catch (error) {
    setMessage(error.message);
  } finally {
    button.disabled = false;
  }
}

async function logoutStaff() {
  const button = $("logoutBtn");
  button.disabled = true;

  try {
    const response = await fetch("/staff-api/logout", {
      method: "POST",
      credentials: "same-origin",
      headers: {
        "X-CSRF-Token": csrfToken
      }
    });

    if (!response.ok) {
      throw new Error("Logout failed. Please try again.");
    }

    csrfToken = null;
    repairs = [];
    selectedRepairId = null;

    window.location.replace("/staff/login");
  } catch (error) {
    setMessage(error.message);
    button.disabled = false;
  }
}

$("logoutBtn").addEventListener("click", logoutStaff);

$("refreshBtn").addEventListener("click", loadRepairs);
$("searchInput").addEventListener("input", renderRepairs);
$("statusFilter").addEventListener("change", renderRepairs);
$("saveStatusBtn").addEventListener("click", saveStatus);

setMessage(
  "Verifying staff session..."
);

initialiseSession().catch(error => {
  setMessage(error.message);
});

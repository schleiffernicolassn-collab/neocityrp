const resource = window.GetParentResourceName ? GetParentResourceName() : 'neocity-ems';

function post(endpoint, data) {
  return fetch(`https://${resource}/${endpoint}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data || {}),
  }).catch(() => {});
}

function esc(s) {
  return String(s == null ? '' : s)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

const $ = (id) => document.getElementById(id);
const menu = $('menu');

function setDuty(onDuty) {
  const bar = $('dutyBar');
  bar.className = 'duty ' + (onDuty ? 'on' : 'off');
  bar.textContent = onDuty ? '🟢 En service — tu reçois les appels' : '🟡 Hors service — prends ton service à l\'hôpital';
}

function switchTab(name) {
  document.querySelectorAll('.tab').forEach(t =>
    t.classList.toggle('active', t.dataset.tab === name));
  document.querySelectorAll('.panel').forEach(p =>
    p.classList.toggle('active', p.id === 'tab-' + name));
}

document.querySelectorAll('.tab').forEach(t =>
  t.addEventListener('click', () => switchTab(t.dataset.tab)));

function renderCalls(calls) {
  const box = $('callsList');
  if (!calls || calls.length === 0) {
    box.innerHTML = '<div class="empty">Aucun appel en cours. ☕</div>';
    return;
  }
  box.innerHTML = calls.map(c => `
    <div class="call ${c.accepted ? 'accepted' : ''}">
      <div class="callHead">${c.accepted ? '✅' : '🚨'} Appel #${c.id} — ${esc(c.name)}</div>
      <div>${esc(c.message)}</div>
      ${c.accepted ? '' : `<button class="btn small primary" data-accept="${c.id}">Accepter (GPS)</button>`}
    </div>`).join('');
  box.querySelectorAll('[data-accept]').forEach(b =>
    b.addEventListener('click', () =>
      post('action', { action: 'acceptCall', id: Number(b.dataset.accept) })));
}

function renderDutyList(list) {
  const box = $('dutyList');
  if (!list || list.length === 0) {
    box.innerHTML = '<div class="empty">Personne en service.</div>';
    return;
  }
  box.innerHTML = list.map(p =>
    `<div class="dutyEntry">🟢 <b>${esc(p.name)}</b> — ${esc(p.gradeLabel || ('grade ' + p.grade))}</div>`
  ).join('');
}

function renderVehicles(vehicles, grade) {
  $('vehiclesList').innerHTML = (vehicles || []).map(v => {
    const locked = grade < v.minGrade;
    return `<button class="btn" data-vehicle="${esc(v.model)}" ${locked ? 'disabled' : ''}>
      🚑 ${esc(v.label)}${locked ? ` (grade ${v.minGrade}+)` : ''}</button>`;
  }).join('');
  document.querySelectorAll('[data-vehicle]').forEach(b =>
    b.addEventListener('click', () =>
      post('action', { action: 'vehicle', model: b.dataset.vehicle })));
}

function renderPresets(presets) {
  $('presets').innerHTML = (presets || []).map(a =>
    `<button class="btn small" data-preset="${a}">${a}$</button>`).join('');
  document.querySelectorAll('[data-preset]').forEach(b =>
    b.addEventListener('click', () =>
      post('action', { action: 'bill', amount: Number(b.dataset.preset) })));
}

// Boutons statiques du menu
document.addEventListener('click', (e) => {
  const btn = e.target.closest('[data-action]');
  if (!btn || btn.disabled) return;
  post('action', {
    action: btn.dataset.action,
    outfit: btn.dataset.outfit,
    bossAction: btn.dataset.boss,
  });
});

$('closeBtn').addEventListener('click', () => post('close'));
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && !menu.classList.contains('hidden')) post('close');
});

$('billCustom').addEventListener('click', () => {
  const amount = Number($('billAmount').value);
  if (amount > 0) post('action', { action: 'bill', amount });
});
$('announceBtn').addEventListener('click', () => {
  const message = $('announceMsg').value.trim();
  if (message) { post('action', { action: 'announce', message }); $('announceMsg').value = ''; }
});
$('societyDeposit').addEventListener('click', () => {
  const amount = Number($('societyAmount').value);
  if (amount > 0) post('action', { action: 'society', societyAction: 'deposit', amount });
});
$('societyWithdraw').addEventListener('click', () => {
  const amount = Number($('societyAmount').value);
  if (amount > 0) post('action', { action: 'society', societyAction: 'withdraw', amount });
});
$('billAccept').addEventListener('click', () => post('billAnswer', { accepted: true }));
$('billRefuse').addEventListener('click', () => post('billAnswer', { accepted: false }));
$('deathCallBtn').addEventListener('click', () => post('deathCall'));
$('deathRespawnBtn').addEventListener('click', () => post('deathRespawn'));

// Facture : masquage automatique après le délai
let billTimer = null;
function showBill(data) {
  $('billText').innerHTML =
    `<b>${esc(data.from)}</b> te facture <b>${data.amount}$</b> pour les soins.`;
  $('billKeys').textContent =
    `[${data.acceptKey}] Accepter et payer   •   [${data.refuseKey}] Refuser`;
  $('bill').classList.remove('hidden');
  clearTimeout(billTimer);
  billTimer = setTimeout(() => $('bill').classList.add('hidden'),
    (data.timeout || 30) * 1000);
}

// Mort
function formatTime(sec) {
  sec = Math.max(0, sec);
  const m = Math.floor(sec / 60), s = sec % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}
function updateDeath(remaining, emsCount) {
  $('deathTimer').textContent = formatTime(remaining);
  const btn = $('deathRespawnBtn');
  btn.disabled = remaining > 0;
  btn.textContent = remaining > 0
    ? `🏥 Réapparaître à l'hôpital (${formatTime(remaining)})`
    : '🏥 Réapparaître à l\'hôpital';
  if (emsCount !== undefined) {
    $('deathInfo').textContent = emsCount > 0
      ? `${emsCount} EMS en service — appelle-les et attends les secours.`
      : 'Aucun EMS en service pour le moment.';
  }
}

// Messages venant du client Lua
window.addEventListener('message', (event) => {
  const d = event.data;
  switch (d.type) {
    case 'open':
      $('subtitle').textContent =
        `${d.name} — ${d.gradeLabel || ('grade ' + d.grade)}`;
      setDuty(d.onDuty);
      $('bossTab').style.display = d.isBoss ? '' : 'none';
      $('carryBtn').textContent = d.carrying
        ? '🤲 Poser le patient' : '🤲 Porter le patient proche';
      renderVehicles(d.vehicles, d.grade);
      renderPresets(d.presets);
      renderCalls(d.calls);
      renderDutyList(d.dutyList);
      switchTab(d.section || 'actions');
      menu.classList.remove('hidden');
      break;
    case 'close':
      menu.classList.add('hidden');
      break;
    case 'dutyUpdate':
      setDuty(d.onDuty);
      break;
    case 'dutyList':
      renderDutyList(d.dutyList);
      break;
    case 'calls':
      renderCalls(d.calls);
      break;
    case 'progress': {
      $('progressLabel').textContent = d.label;
      $('progress').classList.remove('hidden');
      const bar = $('progressBar');
      bar.style.transition = 'none';
      bar.style.width = '0%';
      requestAnimationFrame(() => {
        bar.style.transition = `width ${d.duration}ms linear`;
        bar.style.width = '100%';
      });
      break;
    }
    case 'progressDone':
      $('progress').classList.add('hidden');
      break;
    case 'bill':
      showBill(d);
      break;
    case 'billHide':
      clearTimeout(billTimer);
      $('bill').classList.add('hidden');
      break;
    case 'deathShow':
      menu.classList.add('hidden');
      $('death').classList.remove('hidden');
      updateDeath(d.remaining, d.emsCount);
      break;
    case 'deathUpdate':
      updateDeath(d.remaining);
      break;
    case 'deathHide':
      $('death').classList.add('hidden');
      break;
  }
});

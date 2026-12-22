const resource = window.GetParentResourceName ? GetParentResourceName() : 'neocity-parkings';
function post(endpoint, data) {
  return fetch('https://' + resource + '/' + endpoint, {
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

function render(d) {
  $('title').textContent = d.title || 'Menu';
  $('subtitle').textContent = d.subtitle || '';
  $('amountRow').classList.toggle('hidden', !d.showAmount);
  $('messageRow').classList.toggle('hidden', !d.showMessage);
  $('buttons').innerHTML = (d.buttons || []).map(b =>
    '<button class="btn" data-id="' + esc(b.id) + '"' + (b.disabled ? ' disabled' : '') + '>' +
    esc(b.label) + '</button>').join('');
  document.querySelectorAll('[data-id]').forEach(btn =>
    btn.addEventListener('click', () => {
      post('action', {
        id: btn.dataset.id,
        amount: Number($('amount').value) || 0,
        message: $('message').value.trim(),
      });
    }));
  $('menu').classList.remove('hidden');
}

$('closeBtn').addEventListener('click', () => post('close'));
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && !$('menu').classList.contains('hidden')) post('close');
});

let fineTimer = null;
window.addEventListener('message', (event) => {
  const d = event.data;
  if (d.type === 'open') render(d);
  if (d.type === 'close') $('menu').classList.add('hidden');
  if (d.type === 'fine') {
    $('fineText').innerHTML = '<b>' + esc(d.from) + '</b> te met une amende de <b>' + d.amount + '$</b>.';
    $('fineKeys').textContent = '[' + d.acceptKey + '] Accepter et payer   •   [' + d.refuseKey + '] Refuser';
    $('fine').classList.remove('hidden');
    clearTimeout(fineTimer);
    fineTimer = setTimeout(() => $('fine').classList.add('hidden'), (d.timeout || 30) * 1000);
  }
  if (d.type === 'fineHide') $('fine').classList.add('hidden');
});

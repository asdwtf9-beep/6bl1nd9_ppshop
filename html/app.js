'use strict';

const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : '6bl1nd9_ppshop';
const CODE_LABEL = { vehicle: 'codeVehicle', weapon: 'codeWeapon', item: 'codeItem' };
const AMOUNT_LABEL = { weapon: 'amountWeapon', item: 'amountItem', money: 'amountMoney' };
let DEPARTMENTS = {}, KIND_NAMES = {}; /* enabled departments, and the singular name of every kind */

const $ = id => document.getElementById(id);
const S = { products: [], balance: 0, admin: false, pointName: '', currency: '', moneyFormat: '{amount} {currency}', thousands: ' ', names: {}, ox: false, limit: {}, texts: {}, images: {}, perCategory: 6, showHistory: true, tab: 'all', search: '', cart: new Map(), receipt: null, busy: false };

const T = (key, v = {}) => String(S.texts[key] ?? key).replace(/\{(\w+)\}/g, (m, k) => v[k] ?? m);
const formatNumber = n => Math.trunc(Number(n) || 0).toString().replace(/\B(?=(\d{3})+(?!\d))/g, S.thousands.replace(' ', '\u00a0'));
const formatMoney = n => S.moneyFormat.replace(/\{(\w+)\}/g, (m, k) => ({ amount: formatNumber(n), currency: S.currency })[k] ?? m).replace(/ /g, '\u00a0');
const formatPoints = n => `${formatNumber(n)}\u00a0${S.pointName}`;
const priceOf = t => t.sale ?? t.price;
const nameOf = t => t.name || (t.kind === 'money' ? formatMoney(t.amount) : S.names[t.code] || t.code);
const visibleProducts = () => S.products.filter(t => DEPARTMENTS[t.kind] && (!t.hidden || S.admin));
const product = id => S.products.find(t => t.id === id);

function el(tag, attrs = {}, ...children) {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') n.className = v;
    else if (k.startsWith('on')) n.addEventListener(k.slice(2), v);
    else if (k.startsWith('aria-')) n.setAttribute(k, v);
    else n[k] = v;
  }
  n.append(...children.filter(g => g !== null && g !== undefined && g !== false));
  return n;
}

async function send(endpoint, payload = {}) {
  try {
    const v = await fetch(`https://${RES}/${endpoint}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(payload) });
    return (await v.json()) || { ok: false, error: T('errNoReply') };
  } catch {
    return { ok: false, error: T('errNoReply') };
  }
}

/* ---------- images ---------- */

const imageUrl = k => (/^(https?|nui):\/\//.test(k) ? k : `img/${k}`);

function imageSources(t) {
  const l = [];
  if (t.image) l.push(imageUrl(t.image));
  if (t.kind === 'vehicle') {
    l.push(`img/${t.code}.webp`);
    if (S.images.vehicleUrl) l.push(S.images.vehicleUrl.replace('{code}', t.code));
  }
  else {
    if (S.ox && S.images.inventory) l.push(`nui://ox_inventory/web/images/${t.code}.png`);
    l.push(`img/${t.code}.png`);
  }
  l.push(`img/empty-${t.kind}.svg`);
  return l;
}

function productImage(t) {
  if (t.kind === 'money' && !t.image) return el('img', { src: imageUrl(S.images.money), alt: '' });
  const l = imageSources(t);
  const n = el('img', { alt: '', draggable: false });
  n.onerror = () => { if (l.length) n.src = l.shift(); };
  n.src = l.shift();
  return n;
}

function tileImage(t) {
  if (t.kind !== 'money' || t.image) return el('div', { class: `pic ${t.kind === 'vehicle' ? '' : 'small'}` }, productImage(t));
  const sorted = S.products.filter(x => x.kind === 'money').map(x => x.amount).sort((a, b) => a - b);
  const count = Math.min(6, sorted.indexOf(t.amount) + 1);
  const stack = el('div', { class: 'cash-stack' });
  for (let i = 0; i < count; i++) {
    const k = i - (count - 1) / 2;
    const p = el('img', { src: imageUrl(S.images.money), alt: '', draggable: false });
    p.style.transform = `translate(${k * 0.9}rem,${-i * 0.6}rem) rotate(${k * 6 - 5}deg)`;
    stack.append(p);
  }
  return el('div', { class: 'pic' }, stack);
}

/* ---------- shelves ---------- */

function subtitle(t) {
  const count = S.cart.get(t.id);
  if (count) return count > 1 ? T('inCartMany', { n: count }) : T('inCart');
  if (priceOf(t) > S.balance) return T('missingShort', { points: formatPoints(priceOf(t) - S.balance) });
  if (t.hidden) return T('hidden');
  if (t.sub) return t.sub;
  if (t.kind === 'item') return T('pieces', { n: formatNumber(t.amount) });
  if (t.kind === 'weapon') return t.amount > 0 ? T('withAmmo', { n: formatNumber(t.amount) }) : T('melee');
  return t.kind === 'money' ? T('cash') : KIND_NAMES[t.kind];
}

function tile(t) {
  const classes = ['tile', S.cart.has(t.id) && 'sel', priceOf(t) > S.balance && 'short', t.hidden && 'unlisted'].filter(Boolean).join(' ');
  return el('button', { class: classes, title: nameOf(t), 'aria-label': `${nameOf(t)}, ${formatPoints(priceOf(t))}`, onclick: () => addToCart(t) },
    tileImage(t),
    el('div', { class: 'tag' },
      el('div', {}, el('b', {}, nameOf(t)), el('span', {}, subtitle(t))),
      el('div', { class: 'price' }, t.sale != null && el('s', {}, formatNumber(t.price)), el('strong', {}, formatNumber(priceOf(t))))));
}

function shelves(list, columns) {
  const r = el('div', { class: `shelves ${columns === 6 ? 'six' : ''}` }, ...list.map(tile));
  for (let i = list.length; i % columns; i++) r.append(el('div', { class: 'tile' }));
  return r;
}

function viewAll() {
  const l = visibleProducts();
  if (!l.length) return message(T(S.admin ? 'emptyShopAdmin' : 'emptyShop'));
  const present = Object.keys(DEPARTMENTS).filter(f => l.some(t => t.kind === f));
  if (present.length === 1) return viewDepartment(present[0]);
  return el('div', { class: 'all' }, ...Object.entries(DEPARTMENTS).map(([f, label]) => {
    const k = l.filter(t => t.kind === f);
    return k.length > 0 && el('section', {},
      el('div', { class: 'heading' }, el('h2', {}, label), k.length > S.perCategory && el('button', { onclick: () => openTab(f) }, T('seeAll', { n: k.length }))),
      shelves(k.slice(0, S.perCategory), 3));
  }).filter(Boolean));
}

function viewDepartment(f) {
  const k = visibleProducts().filter(t => t.kind === f);
  return el('section', {}, el('div', { class: 'heading' }, el('h2', {}, DEPARTMENTS[f])), k.length ? shelves(k, 6) : message(T('emptyCategory')));
}

const simplify = s => String(s).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f\s\u00a0]/g, '');
function viewSearch() {
  const q = simplify(S.search);
  const k = visibleProducts().filter(t => simplify(`${nameOf(t)}|${t.sub || ''}|${t.code}|${DEPARTMENTS[t.kind]}`).includes(q));
  return el('section', {}, el('div', { class: 'heading' }, el('h2', {}, T('results', { n: k.length }))), k.length ? shelves(k, 6) : message(T('noResults')));
}

const message = s => el('p', { class: 'message' }, s);

/* ---------- purchase history ---------- */

const STATUS = { partial: 'statusPartial', refunded: 'statusRefunded', pending: 'statusPending' };
async function viewHistory(target) {
  const v = await send('history');
  if (S.tab !== 'history' || S.search) return;
  if (!v.ok) return target.replaceChildren(message(v.error));
  if (!v.rows.length) return target.replaceChildren(message(T('emptyHistory')));
  target.replaceChildren(el('div', { class: 'heading' }, el('h2', {}, T('history'))), ...v.rows.map(s => el('div', { class: 'row' },
    el('div', { class: 'name' }, el('b', {}, s.text), s.note && el('span', {}, s.note)),
    el('div', { class: 'col bad' }, STATUS[s.status] ? T(STATUS[s.status]) : ''),
    el('div', { class: 'col' }, s.date),
    el('div', { class: 'amount' }, formatPoints(s.total)))));
}

/* ---------- product manager ---------- */

function viewManager() {
  const hiddenCount = S.products.filter(t => t.hidden).length;
  return el('div', {},
    el('div', { class: 'heading' }, el('h2', {}, T('admin')), el('div', { class: 'actions' },
      hiddenCount > 0 && el('button', { class: 'button secondary', onclick: async () => applyReply(await send('publishAll')) }, T('publishAll', { n: hiddenCount })),
      el('button', { class: 'button', onclick: () => editProduct(null) }, T('newProduct')))),
    ...S.products.map(t => el('div', { class: 'row' },
      el('div', { class: 'thumb' }, productImage(t)),
      el('div', { class: 'name' }, el('b', {}, nameOf(t)), el('span', {}, t.kind === 'money' ? T('cash') : t.code)),
      el('div', { class: 'col' }, KIND_NAMES[t.kind]),
      el('div', { class: 'amount' }, t.sale != null && el('s', {}, formatNumber(t.price)), formatPoints(priceOf(t))),
      el('button', { class: `toggle ${t.hidden ? 'off' : ''}`, onclick: async () => applyReply(await send('save', { ...t, hidden: !t.hidden })) }, T(t.hidden ? 'hidden' : 'visible')),
      el('button', { class: 'edit', onclick: () => editProduct(t) }, T('edit')))));
}

function applyReply(v) {
  if (v.ok && v.products) refresh(v);
  else if (!v.ok) showError(v.error);
  return v.ok;
}

function showError(message) {
  dialog(el('div', { class: 'panel' }, el('h2', {}, T('failedTitle')), el('p', { class: 'error' }, message), el('div', { class: 'buttons' }, el('button', { class: 'button', onclick: closeDialog }, T('ok')))));
}

function editProduct(t) {
  const u = t || { id: 0, kind: 'vehicle', name: '', sub: '', code: '', amount: 1, price: 100, sale: null, image: '', hidden: false };
  const m = {};
  const field = (key, label, value, extra = {}, hint = '') => {
    m[key] = el('input', { value: value ?? '', autocomplete: 'off', spellcheck: false, ...extra });
    return el('label', { class: 'field' }, label, m[key], hint && el('small', {}, hint));
  };
  const numeric = { type: 'number', min: 0, step: 1 };
  m.kind = el('select', {}, ...Object.entries(KIND_NAMES).map(([k, v]) => el('option', { value: k, selected: k === u.kind }, v)));
  const codeField = field('code', '', u.code, { maxLength: 60 }, ' ');
  const amountField = field('amount', '', u.amount, numeric);
  const error = el('p', { class: 'error' });
  const adjust = () => {
    const k = m.kind.value;
    codeField.hidden = k === 'money'; amountField.hidden = k === 'vehicle';
    if (CODE_LABEL[k]) { codeField.firstChild.textContent = T(CODE_LABEL[k]); codeField.lastChild.textContent = T(`${CODE_LABEL[k]}Hint`); }
    if (AMOUNT_LABEL[k]) amountField.firstChild.textContent = T(AMOUNT_LABEL[k]);
  };
  m.kind.onchange = adjust;

  const submit = async () => {
    saveButton.disabled = true;
    const v = await send('save', {
      id: u.id, kind: m.kind.value, name: m.name.value, sub: m.sub.value, code: m.code.value, image: m.image.value, hidden: u.hidden,
      amount: Number(m.amount.value), price: Number(m.price.value), sale: m.sale.value === '' ? null : Number(m.sale.value),
    });
    saveButton.disabled = false;
    if (!v.ok) { error.textContent = v.error; return; }
    closeDialog(); refresh(v);
  };
  const saveButton = el('button', { class: 'button', onclick: submit }, T('save'));
  const deleteButton = el('button', { class: 'button delete', onclick: async () => {
    if (!deleteButton.classList.contains('confirm')) { deleteButton.classList.add('confirm'); deleteButton.textContent = T('deleteSure'); return; }
    const v = await send('delete', { id: u.id });
    if (!v.ok) { error.textContent = v.error; return; }
    closeDialog(); refresh(v);
  } }, T('delete'));

  dialog(el('div', { class: 'panel' },
    el('h2', {}, t ? T('editTitle', { name: nameOf(t) }) : T('newProduct')),
    el('div', { class: 'grid' },
      el('label', { class: 'field' }, T('type'), m.kind), codeField,
      field('name', T('name'), u.name, { maxLength: 60, placeholder: t ? nameOf({ ...u, name: '' }) : '' }, T('nameHint')), field('sub', T('sub'), u.sub, { maxLength: 40 }, T('subHint')),
      field('price', T('price', { unit: S.pointName }), u.price, { ...numeric, min: 1 }), field('sale', T('sale', { unit: S.pointName }), u.sale, numeric, T('saleHint')),
      amountField, field('image', T('image'), u.image, { maxLength: 200 }, T('imageHint'))),
    error,
    el('div', { class: 'buttons' }, t && deleteButton, el('button', { class: 'button secondary', onclick: closeDialog }, T('cancel')), saveButton)));
  adjust(); m.kind.focus();
}

function dialog(content) { $('dialog').replaceChildren(content); $('dialog').hidden = false; }
function closeDialog() { $('dialog').hidden = true; $('dialog').replaceChildren(); }

/* ---------- cart ---------- */

const cartTotal = () => [...S.cart].reduce((o, [id, count]) => o + priceOf(product(id)) * count, 0);
const limit = t => S.limit[t.kind] || 1;

function addToCart(t, step = 1) {
  if (S.busy) return;
  S.receipt = null;
  const previous = S.cart.get(t.id) || 0;
  if (!previous && S.cart.size >= (S.limit.lines || 8)) { S.receipt = { error: T('tooManyLines', { n: S.limit.lines || 8 }) }; return renderCart(); }
  /* when only one can be bought, a second click takes it out again */
  const next = step > 0 && previous >= limit(t) ? (limit(t) === 1 ? 0 : previous) : previous + step;
  if (next > 0) S.cart.set(t.id, next); else S.cart.delete(t.id);
  renderCart(previous ? undefined : t.id); redrawTiles();
}

function renderCart(newId) {
  const list = $('cart-list'), button = $('buy'), empty = !S.cart.size;
  const receipt = empty && S.receipt?.lines, error = S.receipt?.error;
  const bought = receipt && receipt.some(s => s.ok);
  $('receipt').hidden = empty && !receipt && !error;
  $('empty').hidden = !$('receipt').hidden;
  $('cart-title').textContent = T(!receipt ? 'cart' : bought ? 'bought' : 'boughtNothing');
  $('stamp').hidden = !bought;
  $('clear').hidden = empty || S.busy;

  const y = list.scrollTop;
  if (receipt) list.replaceChildren(...receipt.map(s => el('div', { class: 'line' }, el('div', { class: 'thumb' }, productImage(s.product)),
    el('div', { class: 'name' }, s.qty > 1 ? T('quantity', { name: nameOf(s.product), n: s.qty }) : nameOf(s.product), el('small', { class: s.ok ? '' : 'bad' }, s.note)))));
  else list.replaceChildren(...[...S.cart].map(([id, count]) => {
    const t = product(id), multiple = limit(t) > 1;
    return el('div', { class: id === newId ? 'line new' : 'line' }, el('div', { class: 'thumb' }, productImage(t)),
      el('div', { class: 'name' }, nameOf(t), el('div', { class: 'stepper' },
        el('button', { class: multiple ? '' : 'off', 'aria-label': T('less', { name: nameOf(t) }), disabled: S.busy, onclick: () => addToCart(t, -1) }, multiple ? '−' : T('remove')),
        multiple && el('b', {}, count),
        multiple && el('button', { 'aria-label': T('more', { name: nameOf(t) }), disabled: S.busy || count >= limit(t), onclick: () => addToCart(t, 1) }, '+'))),
      el('strong', {}, formatNumber(priceOf(t) * count)));
  }));
  if (error) list.append(el('p', { class: 'error-line bad' }, error));
  list.scrollTop = error || S.cart.has(newId) ? list.scrollHeight : y;

  const o = receipt ? S.receipt.paid : cartTotal(), remaining = receipt ? S.balance : S.balance - o;
  $('total').textContent = formatPoints(o);
  $('remaining').textContent = remaining >= 0 ? T('left', { points: formatPoints(remaining) }) : T('missing', { points: formatPoints(-remaining) });
  $('bar').style.width = `${Math.min(100, (o / Math.max(1, o + remaining)) * 100)}%`;
  $('cart-total').classList.toggle('short', remaining < 0);
  button.disabled = !receipt && (empty || remaining < 0 || S.busy);
  button.textContent = T(receipt ? 'continue' : S.busy ? 'buying' : 'buy');
}

$('clear').onclick = () => { S.cart.clear(); S.receipt = null; renderCart(); redrawTiles(); };
$('logo').onerror = () => { $('logo').hidden = true; };

$('buy').onclick = async () => {
  if (S.receipt?.lines) { S.receipt = null; return renderCart(); }
  if (S.busy || !S.cart.size) return;
  const requested = [...S.cart].map(([id, qty]) => ({ id, qty, product: product(id) }));
  const before = S.balance, total = cartTotal();
  S.busy = true; renderCart();
  const v = await send('buy', { total, lines: requested.map(({ id, qty }) => ({ id, qty })) });
  S.busy = false;
  if (v.ok) {
    S.cart.clear();
    S.receipt = { paid: Math.max(0, before - v.balance), lines: v.lines.map(s => ({ ...s, product: requested.find(k => k.id === s.id).product })) };
  } else S.receipt = { error: v.error };
  refresh(v);
};

/* ---------- shell ---------- */

function tabs() {
  const l = [['all', T('all')], ...Object.entries(DEPARTMENTS)];
  if (S.showHistory) l.push(['history', T('history')]);
  if (S.admin) l.push(['manager', T('admin')]);
  $('tabs').replaceChildren(...l.map(([k, n]) => el('button', { class: k === S.tab && !S.search ? 'active' : '', onclick: () => openTab(k) }, n)));
}

function openTab(k) { S.tab = k; S.search = ''; $('search').value = ''; tabs(); renderView(); }

function renderView(keepScroll) {
  const n = $('view'), y = n.scrollTop;
  if (S.search) n.replaceChildren(viewSearch());
  else if (S.tab === 'all') n.replaceChildren(viewAll());
  else if (S.tab === 'history') { if (!keepScroll) n.replaceChildren(message(T('loading'))); viewHistory(n); }
  else if (S.tab === 'manager') n.replaceChildren(viewManager());
  else n.replaceChildren(viewDepartment(S.tab));
  n.scrollTop = keepScroll ? y : 0;
}

/* the cart does not change the history, so it is not requested again */
function redrawTiles() { if (S.tab !== 'history' || S.search) renderView(true); }

function refresh(v) {
  if (v.products) S.products = v.products;
  if (typeof v.balance === 'number') S.balance = v.balance;
  if (typeof v.admin === 'boolean') S.admin = v.admin;
  for (const id of S.cart.keys()) { const t = product(id); if (!t || (t.hidden && !S.admin)) S.cart.delete(id); }
  if (S.tab === 'manager' && !S.admin) S.tab = 'all';
  $('balance').textContent = formatNumber(S.balance);
  tabs(); renderCart(); renderView(true);
}

const COLORS = {
  accent: 'accent', accentText: 'accent-text', danger: 'danger', success: 'success',
  'sidebar.top': 'sidebar-top', 'sidebar.bottom': 'sidebar-bottom', 'sidebar.glow': 'sidebar-glow', 'sidebar.checkout': 'sidebar-checkout', 'sidebar.text': 'sidebar-text', 'sidebar.muted': 'sidebar-muted',
  'sidebar.receipt': 'receipt', 'sidebar.receiptText': 'receipt-text', 'sidebar.receiptMuted': 'receipt-muted', 'sidebar.receiptLine': 'receipt-line', 'sidebar.receiptImage': 'receipt-image',
  'shelves.background': 'background', 'shelves.tag': 'tag', 'shelves.edge': 'edge', 'shelves.text': 'text', 'shelves.muted': 'muted', 'shelves.balance': 'balance', 'shelves.balanceText': 'balance-text',
};
const clamp = (n, min, max, fallback) => (Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : fallback);

/* settings from config.lua; an invalid value keeps the default from style.css */
function applyLook(d) {
  const st = document.documentElement.style, w = d.window || {};
  for (const [k, v] of Object.entries(COLORS)) {
    const color = k.split('.').reduce((o, r) => o?.[r], d.colors);
    if (typeof color === 'string' && CSS.supports('color', color)) st.setProperty(`--${v}`, color); else st.removeProperty(`--${v}`);
  }
  st.setProperty('--scale', clamp(w.scale, 0.5, 1, 0.84));
  st.setProperty('--radius', `${clamp(w.radius, 0, 80, 28) / 10}rem`);
  st.setProperty('--dim', clamp(w.dim, 0, 1, 0));
  if (d.font) st.setProperty('--font', JSON.stringify(d.font)); else st.removeProperty('--font');

  $('server-name').textContent = d.serverName || ''; $('server-sub').textContent = d.serverSub || '';
  $('logo').hidden = !d.logo;
  if (d.logo) $('logo').src = imageUrl(d.logo);
  $('server').hidden = !d.logo && !d.serverName && !d.serverSub;
  $('shop-title').hidden = !d.title; $('shop-title').textContent = d.title || ''; $('coin').textContent = (d.coin || '').slice(0, 3);
  $('search-box').hidden = d.showSearch === false;
  $('search').placeholder = T('search'); $('search').setAttribute('aria-label', T('search')); $('close').setAttribute('aria-label', T('close'));
  $('clear').textContent = T('clear'); $('stamp').textContent = T('paid'); $('empty-text').textContent = T('cartEmpty'); $('total-label').textContent = T('total');
}

function openShop(d) {
  Object.assign(S, { pointName: d.pointName, currency: d.currency, moneyFormat: d.moneyFormat, thousands: d.thousands, names: d.names, ox: d.ox, limit: d.limits, texts: d.texts, images: d.images, perCategory: d.perCategory || 6, showHistory: d.showHistory !== false, tab: 'all', search: '', receipt: null, busy: false });
  DEPARTMENTS = {}; KIND_NAMES = {};
  for (const c of d.categories) { KIND_NAMES[c.kind] = c.single; if (c.enabled !== false) DEPARTMENTS[c.kind] = c.label; }
  document.documentElement.lang = d.locale;
  S.cart.clear(); $('search').value = ''; closeDialog();
  applyLook(d); refresh(d);
  $('view').scrollTop = 0; $('app').hidden = false; $('backdrop').hidden = false;
}

function closeShop() { $('app').hidden = true; $('backdrop').hidden = true; closeDialog(); send('close'); }

$('close').onclick = closeShop;
$('search').oninput = e => { S.search = e.target.value.trim(); tabs(); renderView(); };
addEventListener('keydown', e => {
  if (e.key !== 'Escape' || $('app').hidden) return;
  if (!$('dialog').hidden) closeDialog(); else if (S.search) openTab(S.tab); else closeShop();
});
addEventListener('message', ({ data }) => {
  if (data?.action === 'open') openShop(data.data);
  else if (data?.action === 'close') { $('app').hidden = true; $('backdrop').hidden = true; closeDialog(); }
  else if (data?.action === 'update' && !$('app').hidden) refresh(data.data);
});

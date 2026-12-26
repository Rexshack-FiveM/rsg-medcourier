// The panel. Shows whatever the client script sends: a title, a status line, one bar, and rows of a label and a value.
const root = document.getElementById('panel')

function h(tag, cls, ...kids) {
  const el = document.createElement(tag)
  if (cls) el.className = cls
  el.append(...kids)
  return el
}
const row = ([label, value], cls) => h('div', 'mrow ' + (cls || ''), h('span', '', label), h('b', '', value))

function draw(d) {
  const parts = [h('h1', '', d.title), h('div', 'status', d.status)]
  if (d.bar) {
    const low = d.bar.low ? 'low' : ''
    const fill = h('i', '')
    fill.style.width = Math.round(Math.max(0, Math.min(1, d.bar.share)) * 100) + '%'
    parts.push(row([d.bar.label, d.bar.value], 'big ' + low), h('div', 'bar ' + low, fill))
  }
  for (const r of d.rows || []) parts.push(row(r))
  parts.push(h('div', 'foot', ...(d.foot || []).map((r) => row(r))))
  root.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  root.replaceChildren(...parts)
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') root.hidden = true
  if (data.action === 'panel') { draw(data); root.hidden = false }
})

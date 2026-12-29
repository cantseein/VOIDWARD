function matches(current: Node, next: Node): boolean {
  if (current.nodeType !== next.nodeType || current.nodeName !== next.nodeName) return false;
  if (current instanceof Element && next instanceof Element) {
    return current.getAttribute('data-action') === next.getAttribute('data-action');
  }
  return true;
}

function update(current: Node, next: Node): void {
  if (current instanceof Element && next instanceof Element) {
    for (const name of current.getAttributeNames()) if (!next.hasAttribute(name)) current.removeAttribute(name);
    for (const attribute of next.attributes) {
      if (current.getAttribute(attribute.name) !== attribute.value) current.setAttribute(attribute.name, attribute.value);
    }
    children(current, next);
  } else if (current.nodeValue !== next.nodeValue) current.nodeValue = next.nodeValue;
}

function children(current: Node, next: Node): void {
  for (let i = 0; i < next.childNodes.length; i++) {
    const incoming = next.childNodes[i];
    if (!incoming) continue;
    const existing = current.childNodes[i];
    if (!existing) current.appendChild(incoming.cloneNode(true));
    else if (matches(existing, incoming)) update(existing, incoming);
    else current.replaceChild(incoming.cloneNode(true), existing);
  }
  while (current.childNodes.length > next.childNodes.length && current.lastChild) current.removeChild(current.lastChild);
}

/** Keep unchanged controls attached when live telemetry updates their surrounding markup. */
export function patchMarkup(element: HTMLElement, markup: string, parser: HTMLTemplateElement): void {
  parser.innerHTML = markup;
  children(element, parser.content);
}

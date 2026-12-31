/* The tag picker. Turns <input data-redverk-tags> into chips with suggestions; the
 * original input stays in the form and holds the names, separated by commas. */
(function () {
  'use strict';

  let count = 0;
  const known = new Map(); // color by name, as told by the server
  const key = (name) => name.toLowerCase();
  const clean = (name) => name.normalize('NFC').replace(/[\s,]+/g, ' ').trim();
  const fill = (text, name) => text.split('{name}').join(name);

  function element(tag, attributes, ...children) {
    const node = document.createElement(tag);
    Object.entries(attributes || {}).forEach(([name, value]) => node.setAttribute(name, value));
    node.append(...children);
    return node;
  }

  function chip(name) {
    const color = known.get(key(name));
    return element('span', { class: 'redverk-tag' + (color === undefined ? '' : ` redverk-tag-c${color}`) }, name);
  }

  class Picker {
    constructor(source, options) {
      this.source = source;
      this.data = source.dataset;
      this.options = options || {};
      this.create = this.data.create === 'true';
      this.names = source.value.split(',').map(clean).filter(Boolean);
      this.found = [];
      this.active = -1;
      this.request = 0;
      this.build();
      this.draw();
    }

    build() {
      const list = `redverk-tags-options-${++count}`;
      this.input = element('input', {
        type: 'text', autocomplete: 'off', maxlength: 500, role: 'combobox', 'aria-expanded': 'false',
        'aria-autocomplete': 'list', 'aria-controls': list,
      });
      if (this.source.id) { // the label now belongs to the visible field
        this.input.id = this.source.id;
        this.source.removeAttribute('id');
      } else if (this.data.label) {
        this.input.setAttribute('aria-label', this.data.label);
      }
      this.list = element('ul', { class: 'redverk-tags-options', role: 'listbox', id: list, hidden: '' });
      this.box = element('span', { class: 'redverk-tags-box' }, this.input);
      this.root = element('span', { class: 'redverk-tags-picker' }, this.box, this.list);
      this.source.type = 'hidden';
      this.source.after(this.root);

      this.input.addEventListener('input', () => this.typed());
      this.input.addEventListener('focus', () => this.suggest());
      this.input.addEventListener('blur', () => {
        // Still active means that the whole window lost focus: don't tag half a word.
        if (document.activeElement !== this.input) this.commit();
        this.close();
      });
      this.input.addEventListener('keydown', (event) => this.key(event));
      this.box.addEventListener('mousedown', (event) => {
        if (event.target === this.box) { event.preventDefault(); this.input.focus(); }
      });
      // Before blur, so that a click on a suggestion isn't lost.
      this.list.addEventListener('mousedown', (event) => {
        event.preventDefault();
        const option = event.target.closest('[role="option"]');
        if (option) this.choose(Number(option.dataset.index));
      });
    }

    draw() {
      this.box.querySelectorAll('.redverk-tag').forEach((node) => node.remove());
      this.names.forEach((name) => {
        const button = element('button', { type: 'button', 'aria-label': fill(this.data.textRemove, name) }, '×');
        button.addEventListener('click', () => { this.remove(name); this.input.focus(); });
        const node = chip(name);
        node.append(button);
        this.input.before(node);
      });
      this.input.placeholder = this.names.length ? '' : this.data.placeholder;
      this.store();
    }

    // Text that isn't a tag yet is included, so submitting the form never loses it.
    store() {
      this.source.value = [...this.names, clean(this.input.value)].filter(Boolean).join(', ');
    }

    has(name) {
      return this.names.some((other) => key(other) === key(name));
    }

    add(name) {
      const cleaned = clean(name);
      if (cleaned && !this.has(cleaned)) this.names.push(cleaned);
    }

    remove(name) {
      this.names = this.names.filter((other) => other !== name);
      this.draw();
    }

    commit() {
      if (!clean(this.input.value)) return;
      this.add(this.input.value);
      this.input.value = '';
      this.draw();
    }

    typed() {
      if (this.input.value.includes(',')) { // typed or pasted
        const parts = this.input.value.split(',');
        const rest = parts.pop();
        parts.forEach((part) => this.add(part));
        this.input.value = rest.trimStart();
        this.draw();
      }
      this.store();
      this.loading = true;
      clearTimeout(this.timer);
      this.timer = setTimeout(() => this.suggest(), 120);
    }

    async suggest() {
      const query = clean(this.input.value);
      const request = ++this.request;
      this.loading = true;
      const url = new URL(this.data.url, window.location.href);
      url.searchParams.set('q', query);
      let tags = [];
      try {
        const response = await fetch(url, { credentials: 'same-origin', headers: { Accept: 'application/json' } });
        if (response.ok) tags = await response.json();
      } catch (error) { /* without suggestions you can still type */ }
      if (request !== this.request) return;
      this.loading = false;
      if (document.activeElement !== this.input) return;

      tags.forEach((tag) => known.set(key(tag.name), tag.color));
      this.found = tags.filter((tag) => !this.has(tag.name));
      const exact = tags.some((tag) => key(tag.name) === key(query));
      if (query && !exact && !this.has(query) && this.create) this.found.push({ name: query, create: true });
      // Enter prefers an existing tag that starts like this, so "bill" becomes "billing"
      // instead of a near-duplicate. A comma always takes the text as it is.
      this.active = !query ? -1 : this.found.findIndex((tag) => !tag.create && key(tag.name) === key(query));
      if (this.active < 0 && query) this.active = this.found.findIndex((tag) => tag.create || key(tag.name).startsWith(key(query)));
      if (this.active < 0 && query && this.found.length) this.active = 0;
      this.open(query);
    }

    open(query) {
      this.list.replaceChildren(...this.found.map((tag, index) => {
        const option = element('li', { role: 'option', id: `${this.list.id}-${index}`, 'data-index': index });
        if (tag.create) option.append(fill(this.data.textCreate, tag.name));
        else option.append(chip(tag.name), element('span', { class: 'redverk-tag-count' }, String(tag.count)));
        return option;
      }));
      if (!this.found.length && query && !this.has(query)) {
        this.list.append(element('li', { class: 'redverk-tags-none', role: 'presentation' }, this.data.textNone));
      }
      this.list.hidden = !this.list.children.length;
      this.input.setAttribute('aria-expanded', String(!this.list.hidden));
      this.highlight();
    }

    highlight() {
      [...this.list.querySelectorAll('[role="option"]')].forEach((option, index) => {
        option.setAttribute('aria-selected', String(index === this.active));
        if (index === this.active) option.scrollIntoView({ block: 'nearest' });
      });
      if (this.active >= 0) this.input.setAttribute('aria-activedescendant', `${this.list.id}-${this.active}`);
      else this.input.removeAttribute('aria-activedescendant');
    }

    close() {
      this.request++;
      this.loading = false;
      clearTimeout(this.timer);
      this.list.hidden = true;
      this.active = -1;
      this.found = [];
      this.input.setAttribute('aria-expanded', 'false');
      this.input.removeAttribute('aria-activedescendant');
    }

    choose(index) {
      this.add(this.found[index].name);
      this.input.value = '';
      this.draw();
      this.suggest();
    }

    key(event) {
      if (event.isComposing) return;
      const typed = clean(this.input.value);
      const isOpen = !this.list.hidden && this.found.length > 0;
      if ((event.key === 'ArrowDown' || event.key === 'ArrowUp') && isOpen) {
        event.preventDefault();
        const step = event.key === 'ArrowDown' ? 1 : -1;
        const from = this.active < 0 && step < 0 ? 0 : this.active;
        this.active = (from + step + this.found.length) % this.found.length;
        this.highlight();
      } else if (event.key === 'Enter' || (event.key === 'Tab' && (typed || this.active >= 0))) {
        if (isOpen && this.active >= 0) {
          event.preventDefault();
          this.choose(this.active);
        } else if (typed) {
          event.preventDefault();
          this.commit();
          this.suggest();
        } else if (event.key === 'Enter' && this.options.onEnter) {
          event.preventDefault();
          this.options.onEnter();
        }
      } else if (event.key === 'Backspace' && !this.input.value && this.names.length) {
        this.names.pop();
        this.draw();
        this.suggest();
      } else if (event.key === 'Escape') {
        // While suggestions load, Escape means "no suggestions", not "cancel".
        if (!this.list.hidden || this.loading) { event.preventDefault(); event.stopPropagation(); this.close(); }
        else if (this.options.onEscape) this.options.onEscape();
      }
    }
  }

  // Tags on the issue page, changed without opening the edit form.
  function inline(root) {
    const list = root.querySelector('.redverk-tags-list');
    const edit = root.querySelector('.redverk-tags-edit');
    const current = () => [...list.querySelectorAll('.redverk-tag')].map((node) => node.textContent);
    edit.hidden = false;

    edit.addEventListener('click', () => {
      list.querySelectorAll('.redverk-tag').forEach((node) => {
        const color = node.className.match(/redverk-tag-c(\d+)/);
        if (color) known.set(key(node.textContent), color[1]);
      });
      const before = current();
      const source = element('input', { type: 'text' });
      Object.assign(source.dataset, root.dataset);
      source.value = before.join(', ');
      const save = element('button', { type: 'button' }, root.dataset.textSave);
      const cancel = element('button', { type: 'button' }, root.dataset.textCancel);
      const error = element('p', { class: 'redverk-tags-error', role: 'alert', hidden: '' });
      const editor = element('span', { class: 'redverk-tags-editor' }, source, element('span', { class: 'redverk-tags-actions' }, save, cancel), error);
      list.hidden = edit.hidden = true;
      root.append(editor);

      const finish = () => { editor.remove(); list.hidden = edit.hidden = false; edit.focus(); };
      const submit = async () => {
        if (save.disabled) return;
        picker.commit();
        const names = picker.names.map(key);
        const add = picker.names.filter((name) => !before.some((other) => key(other) === key(name)));
        const remove = before.filter((name) => !names.includes(key(name)));
        if (!add.length && !remove.length) { finish(); return; }
        save.disabled = true;
        error.hidden = true;
        let errors = [root.dataset.textFailed];
        try {
          const token = document.querySelector('meta[name="csrf-token"]');
          const response = await fetch(root.dataset.updateUrl, {
            method: 'PATCH',
            credentials: 'same-origin',
            headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': token ? token.content : '' },
            body: JSON.stringify({ add, remove }),
          });
          const result = await response.json();
          if (response.ok) {
            list.innerHTML = result.html; // built and escaped by the server
            // Keep the edit form below in step, so that saving it doesn't undo this.
            document.dispatchEvent(new CustomEvent('redverk-tags:saved', { detail: result }));
            finish();
            return;
          }
          if (result.errors) errors = result.errors;
        } catch (failure) { /* shown below */ }
        save.disabled = false;
        error.textContent = errors.join(' ');
        error.hidden = false;
      };
      const picker = new Picker(source, { onEnter: submit, onEscape: finish });
      save.addEventListener('click', submit);
      cancel.addEventListener('click', finish);
      picker.input.focus();
    });
  }

  function enhance() {
    document.querySelectorAll('input[data-redverk-tags]').forEach((source) => {
      if (source.redverkTags) return;
      source.redverkTags = new Picker(source);
    });
    document.querySelectorAll('.redverk-tags-inline').forEach((root) => {
      if (root.redverkTags) return;
      root.redverkTags = true;
      inline(root);
    });
  }

  document.addEventListener('redverk-tags:saved', (event) => {
    // The form may only skip its conflict check for our own change, not for someone else's.
    const version = document.getElementById('issue_lock_version');
    if (version && version.value === String(event.detail.lock_version_was)) version.value = event.detail.lock_version;
    const source = document.querySelector('input[name="issue[tag_names]"]');
    if (!source || !source.redverkTags) return;
    event.detail.tags.forEach((tag) => known.set(key(tag.name), tag.color));
    source.redverkTags.names = event.detail.tags.map((tag) => tag.name);
    source.redverkTags.draw();
  });

  function admin() {
    const search = document.getElementById('redverk-tags-search');
    if (!search) return;
    search.closest('p').hidden = false;
    search.addEventListener('input', () => {
      const query = key(clean(search.value));
      document.querySelectorAll('table.redverk-tags-admin tbody tr').forEach((row) => {
        row.hidden = !row.dataset.name.includes(query);
      });
    });
    search.addEventListener('keydown', (event) => { if (event.key === 'Enter') event.preventDefault(); });
  }

  function start() {
    enhance();
    admin();
    // Redmine replaces the issue form when the tracker, status or project changes.
    if (window.jQuery) window.jQuery(document).on('ajaxComplete', enhance);
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();

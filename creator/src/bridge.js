// © 2026 Byleem Codex.
// Puente con la app de escritorio (Pixmotor Studio). En el navegador no existe y `PXBridge.native` es false:
// el resto de la interfaz usa entonces su comportamiento web (descargas, almacenamiento local, catálogo incrustado).
// En escritorio, la app nativa inyecta funciones `px_*` (webview.bind) que devuelven promesas con JSON.
'use strict';
(function () {
  const native = typeof window.px_info === 'function';
  const listeners = [];
  const B = {
    native,
    info: null, // {app, version, platform, selftest, ...} (solo escritorio)
    // Llama a una función nativa; rechaza con Error si el resultado trae ok:false.
    async call(name, ...args) {
      if (!native) throw new Error('Función solo disponible en la app de escritorio.');
      const fn = window['px_' + name];
      if (typeof fn !== 'function') throw new Error('El puente nativo no tiene px_' + name);
      const r = await fn(...args);
      if (r && r.ok === false) throw new Error(r.error || 'Error nativo');
      return r;
    },
    log(m) { if (native && typeof window.px_log === 'function') window.px_log(String(m)); },
    // Eventos enviados por la app nativa (progreso de la exportación, etc.)
    on(fn) { listeners.push(fn); },
    _emit(evt) { for (const fn of listeners) { try { fn(evt); } catch (e) { console.error(e); } } },
    // Ajustes persistentes: en escritorio en un archivo de la app; en el navegador, almacenamiento local.
    settings: {
      data: {},
      get(k, dflt) { return k in B.settings.data ? B.settings.data[k] : dflt; },
      set(k, v) {
        B.settings.data[k] = v;
        clearTimeout(B.settings._t);
        B.settings._t = setTimeout(() => {
          if (native) B.call('settings_set', B.settings.data).catch(() => {});
          else { try { localStorage.setItem('paradice-studio:v1:ajustes', JSON.stringify(B.settings.data)); } catch (e) { /* sin almacenamiento */ } }
        }, 150);
      },
    },
    async init() {
      if (native) {
        B.info = await B.call('info');
        document.documentElement.classList.add('desktop');
        try { B.settings.data = (await B.call('settings_get')).settings || {}; } catch (e) { B.settings.data = {}; }
      } else {
        try { B.settings.data = JSON.parse(localStorage.getItem('paradice-studio:v1:ajustes')) || {}; } catch (e) { B.settings.data = {}; }
      }
    },
  };
  window.__pxEvent = (evt) => B._emit(evt);
  if (native && typeof window.px_log === 'function') { // errores de la interfaz -> registro de la app (diagnóstico)
    const send = (m) => { try { window.px_log(String(m)); } catch (e) { /* sin puente */ } };
    window.addEventListener('error', (e) => send('error: ' + e.message + ' @' + (e.filename || '').slice(-30) + ':' + e.lineno));
    window.addEventListener('unhandledrejection', (e) => send('promesa rechazada: ' + (e.reason && e.reason.message || e.reason)));
    const ce = console.error.bind(console); console.error = (...a) => { send('console.error: ' + a.join(' ')); ce(...a); };
    send('interfaz cargada');
  }
  window.PXBridge = B;
  window.PXModules = [];
})();

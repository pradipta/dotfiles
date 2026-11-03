// ==UserScript==
// @name         GitHub SSO Auto Continue
// @namespace    https://github.com/pradipta/dotfiles
// @version      1.2
// @description  Auto-submits the GitHub Enterprise SSO prompt and picks your account on the Microsoft sign-in page.
// @author       pradipta
// @match        https://github.com/*
// @match        https://github.uberinternal.com/*
// @match        https://login.microsoftonline.com/*
// @grant        GM_getValue
// @grant        GM_setValue
// @grant        GM_registerMenuCommand
// @run-at       document-start
// @updateURL    https://raw.githubusercontent.com/pradipta/dotfiles/main/tampermonkey/github-sso-auto-continue.user.js
// @downloadURL  https://raw.githubusercontent.com/pradipta/dotfiles/main/tampermonkey/github-sso-auto-continue.user.js
// ==/UserScript==

(function () {
    'use strict';

    // Account to auto-select on the Microsoft account picker. Stored per-install
    // via GM_setValue so this file stays free of anyone's address — set yours from
    // the Tampermonkey tray menu: "Set SSO account…".
    const EMAIL_KEY = 'ssoAccountEmail';
    const DEBUG = GM_getValue('ssoDebug', false);

    const MAX_ATTEMPTS = 20;
    const RETRY_MS = 300;

    const log = (...args) => {
        if (DEBUG) console.log('%c[SSO]', 'color: #00bcd4; font-weight: bold;', ...args);
    };

    GM_registerMenuCommand('Set SSO account…', () => {
        const next = prompt('Account to auto-select on the Microsoft sign-in page:', GM_getValue(EMAIL_KEY, ''));
        if (next !== null) GM_setValue(EMAIL_KEY, next.trim());
    });

    GM_registerMenuCommand(`${DEBUG ? 'Disable' : 'Enable'} SSO debug logging`, () => {
        GM_setValue('ssoDebug', !DEBUG);
    });

    const isVisible = (el) => !!el && el.offsetParent !== null;

    log('injected |', location.href, '| readyState:', document.readyState);

    // Step 1: GitHub Enterprise SSO "Continue" prompt.
    const trySubmitSso = (source) => {
        const form = document.querySelector('form[action*="/saml/initiate"]');
        log(`[sso] try from ${source} | form:`, !!form, '| visible:', isVisible(form));

        if (form && isVisible(form)) {
            log('[sso] submitting', form.action);
            form.submit();
            return true;
        }
        return false;
    };

    // Step 2: Microsoft account picker — select the configured account.
    // Fires only when the picker is actually rendered. On the password page, the
    // "Stay signed in?" prompt, or an already-signed-in session there is no tile,
    // so this is a no-op.
    let picked = false;
    const trySelectAccount = (source) => {
        if (picked) return true;

        const email = GM_getValue(EMAIL_KEY, '');
        if (!email) {
            log('[picker] no account configured — set one from the Tampermonkey menu');
            return true; // nothing to wait for; stop retrying
        }

        // One tile per session. The overflow button carries "<email>-menu-dots",
        // so match the exact value to avoid clicking it instead.
        const tile = document.querySelector(`.tile [data-test-id="${CSS.escape(email)}"]`);
        log(`[picker] try from ${source} | tile:`, !!tile, '| visible:', isVisible(tile));

        if (!tile || !isVisible(tile)) return false;

        log('[picker] selecting', email);
        picked = true;
        tile.click();
        return true;
    };

    const attempt = location.hostname === 'login.microsoftonline.com'
        ? trySelectAccount
        : trySubmitSso;

    window.addEventListener('load', () => attempt('load'));
    document.addEventListener('turbo:load', () => attempt('turbo:load'));

    // The picker is rendered client-side by Knockout, so watch for it.
    const observer = new MutationObserver(() => {
        if (attempt('mutation')) stop();
    });
    observer.observe(document.documentElement, { childList: true, subtree: true });

    let attempts = 0;
    const interval = setInterval(() => {
        if (attempt('interval') || ++attempts > MAX_ATTEMPTS) stop();
    }, RETRY_MS);

    function stop() {
        clearInterval(interval);
        observer.disconnect();
        log('stopped');
    }
})();

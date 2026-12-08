/* ============================================================
   EasyLaunchPad — minimal landing interactions
   Modal + redemption code validation (SHA-256, see js/codes.js)
   ============================================================ */

(function () {
  "use strict";

  var modal = document.getElementById("modal");
  var closeBtn = document.getElementById("modal-close");
  var form = document.getElementById("redeem-form");
  var input = document.getElementById("code-input");
  var statusEl = document.getElementById("redeem-status");
  var entryView = document.getElementById("modal-entry");
  var panel = document.getElementById("download-panel");
  var payModal = document.getElementById("pay-modal");
  var payClose = document.getElementById("pay-close");
  var payRedeemBtn = document.getElementById("pay-redeem-btn");
  var getBtn = document.getElementById("get-btn");

  var HASHES = (window.REDEMPTION_CODES || []).map(function (h) {
    return String(h).toLowerCase();
  });

  /* ---------- modals (no persistence: state resets on refresh) ---------- */
  function openModal() {
    modal.hidden = false;
    entryView.hidden = false;
    panel.hidden = true;
    document.body.style.overflow = "hidden";
    setTimeout(function () { input.focus(); }, 50);
  }

  function closeModal() {
    modal.hidden = true;
    document.body.style.overflow = "";
  }

  function openPayModal() {
    payModal.hidden = false;
    document.body.style.overflow = "hidden";
  }

  function closePayModal() {
    payModal.hidden = true;
    document.body.style.overflow = "";
  }

  /* ---------- get button: fake verification, then pay modal ---------- */
  var PAY_DELAY = 1900;
  if (getBtn) {
    var getBtnHTML = getBtn.innerHTML;
    getBtn.addEventListener("click", function () {
      if (getBtn.classList.contains("is-loading")) return;
      // Lock the button to its current size so the layout does not shift
      getBtn.style.width = getBtn.offsetWidth + "px";
      getBtn.classList.add("is-loading");
      getBtn.disabled = true;
      getBtn.innerHTML = '<span class="spinner" aria-hidden="true"></span>Verifying…';
      setTimeout(function () {
        getBtn.classList.remove("is-loading");
        getBtn.disabled = false;
        getBtn.innerHTML = getBtnHTML;
        getBtn.style.width = "";
        openPayModal();
      }, PAY_DELAY);
    });
  }
  payClose.addEventListener("click", closePayModal);
  payModal.addEventListener("click", function (ev) {
    if (ev.target === payModal) closePayModal();
  });
  if (payRedeemBtn) {
    payRedeemBtn.addEventListener("click", function () {
      closePayModal();
      openModal();
    });
  }

  Array.prototype.forEach.call(
    document.querySelectorAll("[data-open-modal]"),
    function (btn) { btn.addEventListener("click", openModal); }
  );
  closeBtn.addEventListener("click", closeModal);
  modal.addEventListener("click", function (ev) {
    if (ev.target === modal) closeModal();
  });
  document.addEventListener("keydown", function (ev) {
    if (ev.key === "Escape") {
      if (!modal.hidden) closeModal();
      if (!payModal.hidden) closePayModal();
    }
  });

  /* ---------- redemption ---------- */
  function setStatus(text, cls) {
    statusEl.textContent = text;
    statusEl.className = "status" + (cls ? " " + cls : "");
    if (!cls) {
      var cur = document.createElement("span");
      cur.className = "cursor";
      cur.textContent = "_";
      statusEl.appendChild(cur);
    }
  }

  // Normalize: uppercase, strip everything that is not A-Z0-9
  function normalize(code) {
    return String(code || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  }

  function sha256Hex(str) {
    var bytes = new Uint8Array(str.length);
    for (var i = 0; i < str.length; i++) bytes[i] = str.charCodeAt(i) & 0xff;
    return crypto.subtle.digest("SHA-256", bytes).then(function (buf) {
      var view = new Uint8Array(buf);
      var hex = "";
      for (var j = 0; j < view.length; j++) {
        hex += (view[j] < 16 ? "0" : "") + view[j].toString(16);
      }
      return hex;
    });
  }

  if (form) {
    form.addEventListener("submit", function (ev) {
      ev.preventDefault();
      var normalized = normalize(input.value);

      if (!normalized) {
        setStatus("✕ Empty input — enter a code", "err");
        return;
      }
      if (!HASHES.length) {
        setStatus("✕ No code database loaded (js/codes.js)", "err");
        return;
      }

      setStatus("Verifying checksum ...", "");
      sha256Hex(normalized).then(function (hex) {
        if (HASHES.indexOf(hex) !== -1) {
          entryView.hidden = true;
          panel.hidden = false;
        } else {
          setStatus("✕ Checksum failed — code not recognized", "err");
          modal.classList.remove("shake");
          void modal.offsetWidth; // restart animation
          modal.classList.add("shake");
        }
      }).catch(function () {
        setStatus("✕ Crypto unavailable — use a modern browser", "err");
      });
    });
  }
})();

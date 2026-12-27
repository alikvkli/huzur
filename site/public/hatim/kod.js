// Davet kodu adresin parça bölümündedir; sunucuya gitmez.
const kod = decodeURIComponent(location.hash.slice(1)).toUpperCase().replace(/[\s-]/g, "");
if (/^[A-HJKMNP-Z2-9]{8}$/.test(kod)) {
  document.getElementById("kod").textContent = kod.slice(0, 4) + " " + kod.slice(4);
  document.getElementById("davet").hidden = false;
}

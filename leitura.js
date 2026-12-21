// Desburla: mede até onde leu quem chegou por um link pessoal (?c=CODIGO).
// Sem código, não mede nada. Sem cookies: o código fica só no localStorage deste browser.
(function () {
  var URL_API = "https://ngjdcasjdbkmebkhgqik.supabase.co/rest/v1/leituras";
  var CHAVE = "sb_publishable_3xDuzhmfEX1JPgqGM_KW2A_cQAGpu4r";
  var p = new URLSearchParams(location.search).get("c");
  if (p && /^[A-Za-z0-9_-]{1,40}$/.test(p)) { try { localStorage.setItem("dsb_c", p); } catch (e) {} }
  var c = p; try { c = c || localStorage.getItem("dsb_c"); } catch (e) {}
  if (!c || !/^[A-Za-z0-9_-]{1,40}$/.test(c)) return;
  if (navigator.doNotTrack === "1") return;

  var pagina = location.pathname.split("/").pop() || "index.html";
  var inicio = Date.now(), max = 0, enviado = {}, seccao = "";
  var titulos = [].slice.call(document.querySelectorAll("main h1, main h2, main h3"));

  function enviar(pct) {
    if (enviado[pct]) return; enviado[pct] = 1;
    var corpo = JSON.stringify({ contacto: c, pagina: pagina.slice(0, 80), percent: pct,
      seccao: (seccao || "").slice(0, 80), segundos: Math.round((Date.now() - inicio) / 1000) });
    fetch(URL_API, { method: "POST", keepalive: true, headers: { "apikey": CHAVE,
      "Authorization": "Bearer " + CHAVE, "Content-Type": "application/json", "Prefer": "return=minimal" }, body: corpo })
      .catch(function () {});
  }
  function medir() {
    var h = document.documentElement, total = h.scrollHeight - innerHeight;
    var pct = total <= 0 ? 100 : Math.min(100, Math.round(100 * scrollY / total));
    for (var i = 0; i < titulos.length; i++) if (titulos[i].getBoundingClientRect().top < innerHeight * 0.5) seccao = titulos[i].textContent.trim();
    if (pct > max) max = pct;
    [25, 50, 75, 100].forEach(function (m) { if (max >= m) enviar(m); });
  }
  enviar(0);
  addEventListener("scroll", function () { clearTimeout(medir.t); medir.t = setTimeout(medir, 300); }, { passive: true });
})();

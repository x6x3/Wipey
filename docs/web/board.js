(() => {
  const el = document.querySelector("#board");
  const seq = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join("");
  const grad = (id, stops, angle = 0) =>
    `<linearGradient id="${id}" gradientTransform="rotate(${angle} .5 .5)">${stops
      .split(" ")
      .map((c, i, a) => `<stop offset="${i / (a.length - 1)}" stop-color="#${c}"/>`)
      .join("")}</linearGradient>`;
  const defs = `<defs>
    ${grad("face", "393939 212121 111111 191919", 55)}
    ${grad("chrome", "8e8f8d e6e6e6 a7a8a8 fcfcfc 878787 686868 bcbcbc 555555 979797")}
    ${grad("wall", "282828 161616 242424 393939 242424 080808 181818 070707 232323")}
    ${grad("base", "fdfdfd dedede eeeeee b7b7b7", 65)}
    ${grad("pin", "6a6a6a e1e1e1 fdfdfd 888888 515151")}
    <filter id="blur" x="-60%" y="-100%" width="220%" height="300%"><feGaussianBlur stdDeviation="14"/></filter>
    <filter id="fine"><feTurbulence type="fractalNoise" baseFrequency=".74" numOctaves="3" stitchTiles="stitch"/></filter>
  </defs>`;
  const tile = (w, y, r, fill, edge = "", sw = 1) =>
    `<g transform="translate(0 ${y}) scale(1 .555) rotate(45)"><rect x="${-w / 2}" y="${-w / 2}" width="${w}" height="${w}" rx="${r}" fill="${fill}" ${edge ? `stroke="${edge}" stroke-width="${sw}"` : ""}/></g>`;
  const slab = (w, thick, r, side, top) =>
    seq(thick, (i) => tile(w, thick - i, r, side, side, 1.3)) + tile(w, 0, r, top, side, 1);
  const pins = (w, num, h) =>
    seq(
      2,
      (k) =>
        `<g transform="scale(${k ? -1 : 1} 1)">` +
        seq(num, (i) => {
          let x = 17 + ((w - 34) * i) / (num - 1);
          let y = (w - x) * 0.555 - 2;
          return `<rect x="${x - 2}" y="${y}" width="4.4" height="${h}" rx="2" fill="url(#pin)" stroke="#555" stroke-width=".4"/>`;
        }) +
        "</g>",
    );
  const traces = seq(
    4,
    (quadrant) =>
      `<g transform="scale(${quadrant % 2 ? -1 : 1} ${quadrant < 2 ? -1 : 1})">` +
      seq(21, (i) => {
        const k = i % 7,
          g = Math.floor(i / 7);
        let x = 12 + i * 8.7,
          y = (207 - x) * 0.555;
        let bend = 56 + g * 19 + k * 3;
        let d = `M${x} ${y}l${bend} ${bend * 0.555}`;
        let X = x + bend,
          Y = y + bend * 0.555;
        if (g === 0) {
          const dy = 52 - k * 4;
          d += `v${dy}`;
          Y += dy;
        } else {
          const dx = 64 + g * 10 - k * 5;
          d += `h${dx}`;
          X += dx;
        }
        let n = k === 2 || k === 6 ? 18 : g === 0 ? 80 + 4 * k : 72 + ((k * 53 + quadrant * 13) % 132);
        let m = n * 0.555;
        const c = i % 7 === 2 || k === 6;
        d += `l${n} ${m}`;
        if (!c) d += g === 0 ? `v${160}` : `h${260}`;
        return (
          `<path d="${d}" stroke="#c3c4c0" stroke-width="1.1" fill="none"/>` +
          (c
            ? `<circle cx="${X + n}" cy="${Y + m}" r="3.3" stroke="#9a9b98" fill="#fafafa" stroke-width="1.3"/>`
            : "") +
          (i % 3 === 1
            ? `<path class="signal" pathLength="100" d="${d}" stroke="#252525" stroke-width="1.6" fill="none" style="--delay:-${(i * 1.91 + quadrant * 0.68) % 5}s"/>`
            : "")
        );
      }) +
      "</g>",
  );
  const matrix = seq(
    4,
    (i) => `<g transform="rotate(${90 * i})">
      ${seq(
        21,
        (
          j,
        ) => `<path d="M${-100 + j * 10} 128v-16l${(10 - j) * 3} -${10 + Math.abs(j - 10) * 2}v-23" stroke="#898989" fill="none" stroke-width="1.05"/>
      <circle cx="${-100 + j * 10}" cy="128" r="2.5" fill="#555"/>`,
      )}
      <circle cx="119" cy="119" r="5" stroke="#777" fill="#fff"/><circle cx="119" cy="119" r="2.7" fill="#111"/>
    </g>`,
  );
  const grid = seq(24, (i) =>
    seq(24, (j) => {
      const x = (i - 11.5) * 10,
        y = (j - 11.5) * 10;
      const tone = ["#222", "#3c3c3c", "#6c6c6c", "#bbb", "#939393", "#1b1b1b"][
        (i * 3 + j * j + i * j) % 6
      ];
      return `<rect class="bit" x="${x - 3.5}" y="${y - 3.5}" width="7" height="7" fill="${tone}" rx="1.1"/>`;
    }),
  );
  const mark = `<g transform="scale(1 .555) rotate(45) translate(-63 -63) scale(.4921875)">
    <path fill="#fff" d="M0 46H54L81 147L108 46H160L112 210H48ZM134 169L161 78L180 148L207 46H256L208 210H146Z"/></g>`;
  const shade = (w, y, a) => `<g opacity="${a}" filter="url(#blur)">${tile(w, y, 22, "#000")}</g>`;
  const flat = "scale(1 .555) rotate(45)";
  el.innerHTML =
    defs +
    `<g transform="translate(0 88)">${traces}${shade(302, 31, 0.25)}
    ${slab(298, 9, 20, "url(#chrome)", "url(#base)")}
    ${tile(287, 0, 16, "none", "#777")}${tile(279, 0, 12, "none", "#fff", 2)}
    <g transform="${flat}">${matrix}</g>${tile(190, -3, 8, "#555")}
    ${shade(234, 2, 0.46)}
  </g>
  <g class="die"><g transform="translate(0 8)">
    ${pins(184, 33, 25)}
    ${slab(277, 12, 15, "url(#wall)", "#292929")}

    ${tile(278, 0, 15, "#181818", "#111")}
    ${tile(269, 0, 12, "#dededc", "#aaa", 2)}
    <g transform="${flat}">${grid}</g>
    ${shade(219, 0, 0.55)}
  </g></g>
  <g class="lid"><g transform="translate(0 -90)">
    ${pins(166, 30, 48)}
    ${slab(260, 10, 18, "url(#chrome)", "#f4f4f4")}
    ${tile(253, 0, 15, "none", "#777")}
    <g transform="translate(0 -17)">
    ${slab(244, 15, 16, "url(#wall)", "url(#face)")}
    ${tile(243, -0.7, 16, "url(#face)", "#575757", 1.3)}
    ${tile(238, -0.9, 14, "none", "#111")}
    <g transform="${flat}" opacity=".085"><rect width="228" height="228" x="-114" y="-114" filter="url(#fine)"/></g>
    ${mark}
    <g transform="${flat}" fill="#a1a1a1">
      <circle cx="-97" cy="-97" r="3.1"/>
      <text x="-98" y="99" font-size="7" font-family="monospace" letter-spacing="1.3">WIPEY  01</text>
      ${seq(21, (i) => `<rect x="${53 + i * 2.2}" y="92" height="8" width="${i % 3 === 0 ? 1.6 : 0.7}"/>`)}
    </g></g>
  </g></g>`;
  if ("IntersectionObserver" in window) {
    new IntersectionObserver(([entry]) =>
      el.parentElement.classList.toggle("paused", !entry.isIntersecting),
    ).observe(el);
  }
})();

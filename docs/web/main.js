const $ = (css) => document.querySelector(css);
const $$ = (css) => [...document.querySelectorAll(css)];
const kinds = ["Video", "Archives", "Images", "Audio", "Documents", "Other"];
const icons = [
  '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 9h4m10 0h4M3 15h4m10 0h4M7 12h10"/>',
  '<rect x="3" y="4" width="18" height="4" rx="1"/><path d="M5 8v12h14V8M10 12h4"/>',
  '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8" cy="9" r="1.4"/><path d="m4 18 5-5 3 3 4-6 5 6"/>',
  '<path d="M3 10v4m4-8v12M12 3v18m5-14v10m4-7v4"/>',
  '<path d="M5 3h9l5 5v13H5zM14 3v6h5M9 13h6M9 17h5"/>',
  '<path d="M5 3h9l5 5v13H5zM14 3v6h5"/>',
];
const DAY = 864e5;
const now = Date.now();
const pad = (n) => String(n).padStart(2, "0");
const eve = new Date(now - DAY);
const shot = `Screen Recording ${eve.getFullYear()}-${pad(eve.getMonth() + 1)}-${pad(eve.getDate())} at 21.04.17.mov`;

const top14 = [
  ["iPhone17,2_26.1_Restore.ipsw", "Downloads", 18, 11230074112, 1],
  [shot, "Movies", 1, 6840033152, 0],
  ["dyld_shared_cache_arm64e", "Library/Developer", 18, 4910022656, 5],
  ["Xcode_26.2.xip", "Downloads", 12, 3020051968, 1],
  ["IMG_4471.MOV", "Movies", 46, 2370029871, 0],
  ["Photos backup.zip", "Pictures", 97, 1460081204, 1],
  ["session.pcap", "Projects/Captures", 0, 803961447, 5],
  ["ghidra.zip", "Downloads", 31, 612418330, 1],
  ["IMG_4502.MOV", "Movies", 44, 548236071, 0],
  ["Cache.db", "Library/Caches", 0, 391667712, 5],
  ["Mix 03.wav", "Music", 140, 286441036, 3],
  ["Arm reference manual.pdf", "Documents", 203, 134772915, 4],
  ["DSC_0192.NEF", "Pictures", 61, 52840448, 2],
  ["build.log", "Projects", 0, 38160532, 5],
];
let seed = 63;
const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const rest = [
  [(i) => `IMG_${pad(i * 7 + 3).padStart(4, "0")}.HEIC`, "Pictures", 1.2, 4.8, 900, 2],
  [(i) => `Screenshot ${i + 1}.png`, "Pictures/Screenshots", 0.2, 3, 400, 2],
  [(i) => `Notes ${i + 1}.txt`, "Documents", 0.002, 0.05, 160, 4],
  [(i) => `main_${i + 1}.m`, "Projects/Tweaks", 0.002, 0.04, 420, 5],
  [(i) => `${(i * 48271 + 4096).toString(16).padStart(8, "0")}.cache`, "Library/Caches", 0.05, 2.4, 380, 5],
  [(i) => `Track ${pad(i + 1)}.m4a`, "Music", 4, 11, 90, 3],
  [(i) => `Scan ${i + 1}.pdf`, "Documents", 0.3, 6, 60, 4],
].flatMap(([name, dir, low, high, many, kind]) =>
  Array.from({ length: many }, (_, i) => [name(i), dir, Math.floor(rand() * 400), Math.round((low + rand() * (high - low)) * 1e6), kind]),
);
const make = () => [...top14, ...rest].sort((a, b) => b[3] - a[3]);

const size = (n) => {
  const [by, unit] = n >= 1e9 ? [1e9, "GB"] : n >= 1e6 ? [1e6, "MB"] : [1e3, "KB"];
  return +(n / by).toFixed(by === 1e9 ? 2 : by === 1e6 ? 1 : 0) + " " + unit;
};
const when = (days) =>
  days < 1 ? "Today" : days < 2 ? "Yesterday" : new Date(now - days * DAY).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });
const sum = (list) => list.reduce((n, row) => n + row[3], 0);

let files = make();
let kind = -1;
let least = 0;
let up = false;
let pick = null;
let part = 1;
let run = 0;
const search = $(".search input");
const shade = [1, 0.8, 0.62, 0.5, 0.38, 0.27];

$(".types").innerHTML = ["All files", ...kinds].map((name) => `<button>${name}<small></small></button>`).join("");
$(".strip").innerHTML = kinds.map(() => "<span></span>").join("");

function show() {
  const word = search.value.trim().toLowerCase();
  const seen = part < 1 ? files.filter((_, i) => (i * 7919) % 1000 < part * 1000) : files;
  const list = seen.filter(([name, dir, , n, k]) => (kind < 0 || k === kind) && n >= least && `${dir}/${name}`.toLowerCase().includes(word));
  const peak = list[0]?.[3] || 1;
  const sums = kinds.map((_, k) => sum(seen.filter((row) => row[4] === k)));
  if (!list.includes(pick)) pick = null;
  $("#many").textContent = `${list.length.toLocaleString("en")} file${list.length === 1 ? "" : "s"}`;
  $("#total").textContent = list.length ? size(sum(list)) : "";
  $$(".types button").forEach((el, i) => {
    el.setAttribute("aria-pressed", kind === i - 1);
    el.lastChild.textContent = size(i ? sums[i - 1] : sum(seen));
  });
  $$(".strip span").forEach((el, i) => {
    el.style.flexGrow = sums[i];
    el.style.opacity = kind < 0 || kind === i ? shade[i] : 0.12;
  });
  $("#sort span").textContent = up ? "↑" : "↓";
  $("th[aria-sort]").setAttribute("aria-sort", up ? "ascending" : "descending");
  $("tbody").replaceChildren(
    ...(up ? [...list].reverse() : list).slice(0, 100).map((row) => {
      const [name, dir, days, n, k] = row;
      const el = document.createElement("tr");
      el.innerHTML = `<td><button><svg viewBox="0 0 24 24" aria-hidden="true">${icons[k]}</svg><span>${name}</span></button></td><td>${dir}</td><td>${when(days)}</td><td><i><b style="width:${(100 * n) / peak}%"></b></i>${size(n)}</td>`;
      el.row = row;
      el.onclick = () => mark(row);
      return el;
    }),
  );
  if (!list.length) $("tbody").innerHTML = '<tr><td colspan="4">No matching files</td></tr>';
  mark(pick);
}

function mark(row) {
  pick = row;
  $$("tbody tr").forEach((el) => {
    el.toggleAttribute("data-on", !!row && el.row === row);
    el.querySelector("button")?.setAttribute("aria-pressed", !!row && el.row === row);
  });
  $("#path").textContent = row ? `Home/${row[1]}/${row[0]}` : "Home";
  $("#bytes").textContent = row ? `${row[3].toLocaleString("en")} bytes` : "";
  $("#bin").disabled = !row;
}

const top0 = () => ($(".list").scrollTop = 0);
const redo = () => {
  top0();
  show();
};
search.oninput = redo;
$(".least select").onchange = (e) => {
  least = +e.target.value;
  redo();
};
$("#sort").onclick = () => {
  up = !up;
  redo();
};
$$(".types button").forEach((el, i) => {
  el.onclick = () => {
    kind = i - 1 === kind ? -1 : i - 1;
    redo();
  };
});
$("#bin").onclick = () => {
  files = files.filter((row) => row !== pick);
  show();
  $("#path").textContent = "Moved to the Trash. Rescan brings it back here.";
};
$("#again").onclick = () => {
  cancelAnimationFrame(run);
  files = make();
  kind = -1;
  least = 0;
  up = false;
  search.value = "";
  $(".least select").value = "0";
  pick = null;
  top0();
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return show();
  const from = performance.now();
  let last = 0;
  const step = (time) => {
    part = Math.min(1, Math.max(0.01, (time - from) / 1300));
    if (time - last > 70 || part === 1) {
      last = time;
      show();
      if (part < 1) $("#path").textContent = "Scanning Home";
    }
    if (part < 1) run = requestAnimationFrame(step);
  };
  run = requestAnimationFrame(step);
};
$(".mode").onclick = () => {
  const dark = $(".window").classList.toggle("dark");
  $(".mode use").setAttribute("href", dark ? "#sun" : "#moon");
  $(".mode").setAttribute("aria-pressed", dark);
};
pick = files[1];
show();

const pic = $(".shot img");
$$(".steps button").forEach((el) => {
  el.onclick = () => {
    if (el.getAttribute("aria-pressed") === "true") return;
    $$(".steps button").forEach((one) => one.setAttribute("aria-pressed", one === el));
    pic.src = el.dataset.src;
    pic.alt = el.querySelector("strong").textContent + " in Wipey";
  };
});

const $ = (selector) => document.querySelector(selector);
const $$ = (selector) => [...document.querySelectorAll(selector)];
const kinds = ["All files", "Video", "Archives", "Images", "Audio", "Documents", "Other"];
const icons = [
  "",
  '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 9h4m10 0h4M3 15h4m10 0h4"/>',
  '<rect x="3" y="4" width="18" height="4" rx="1"/><path d="M5 8v12h14V8M10 12h4"/>',
  '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8" cy="9" r="1.4"/><path d="m4 18 5-5 3 3 4-6 5 6"/>',
  '<path d="M3 10v4m4-8v12M12 3v18m5-14v10m4-7v4"/>',
  '<path d="M5 3h9l5 5v13H5zM14 3v6h5M9 13h6M9 17h5"/>',
  '<path d="m2 8 10-5 10 5-10 5zM2 12l10 5 10-5M2 16l10 5 10-5"/>',
];
const rows = [
  ["Coastline.mov", "Movies / Exports", "Today", 72400, 1],
  ["Studio Library.zip", "Downloads", "Yesterday", 24100, 2],
  ["Editorial.psd", "Design", "May 12", 14500, 3],
  ["Week 14.mp4", "Movies / Edits", "May 11", 8040, 1],
  ["Field recordings.wav", "Music", "May 9", 5780, 4],
  ["DSC_4728.tiff", "Pictures", "May 8", 4590, 3],
  ["Workspace.tar", "Downloads", "May 6", 2870, 2],
  ["Mountain guide.pdf", "Documents", "May 5", 2190, 5],
  ["Interview.mov", "Movies", "May 5", 1720, 1],
  ["Issue 07.pages", "Documents", "May 3", 1540, 5],
  ["Concert.aiff", "Music", "May 2", 1240, 4],
  ["Preview.bin", "Library / Caches", "May 1", 1040, 6],
  ["Sketch.m4a", "Music", "Apr 29", 920, 4],
  ["Session.log", "Library / Logs", "Apr 28", 750, 6],
];
let category = 0,
  asc = false,
  full = false;
const size = (n) => (n >= 10000 ? (n / 10000).toFixed(2) + " GB" : n / 10 + " MB");
const sum = (list) => list.reduce((n, row) => n + row[3], 0);
const counts = kinds.map((_, k) => sum(rows.filter((row) => !k || row[4] === k)));
const opacity = [1, 0.76, 0.6, 0.47, 0.36, 0.24];
$(".types").innerHTML = kinds
  .map((name, i) => `<button>${name}<small>${size(counts[i])}</small></button>`)
  .join("");
$(".strip").innerHTML = counts
  .slice(1)
  .map((n) => `<span style="flex:${n}"></span>`)
  .join("");
const search = $("input");
const more = document.createElement("button");
more.className = "more";
$(".foot").before(more);
function render() {
  const q = search.value.trim().toLowerCase();
  const list = rows.filter(
    ([name, path, , , k]) =>
      (!category || k === category) && (path + "/" + name).toLowerCase().includes(q),
  );
  const peak = list[0]?.[3] || 1;
  if (asc) list.reverse();
  $("#total").textContent =
    list.length + " file" + (list.length === 1 ? "" : "s") + " · " + size(sum(list));
  $$(".types button").forEach((b, i) => b.setAttribute("aria-pressed", category === i));
  $$(".strip span").forEach(
    (b, i) => (b.style.opacity = category ? (category === i + 1 ? 1 : 0.12) : opacity[i]),
  );
  $("#sort span").textContent = asc ? "↑" : "↓";
  $("th[aria-sort]").setAttribute("aria-sort", asc ? "ascending" : "descending");
  $("tbody").innerHTML =
    list
      .slice(0, full ? list.length : 6)
      .map(
        ([name, path, date, n, k]) =>
          `<tr><td title="${path}/${name}"><svg viewBox="0 0 24 24" aria-hidden="true">${icons[k]}</svg>${name}</td><td>${path}</td><td>${date}</td><td><i><b style="width:${(100 * n) / peak}%"></b></i>${size(n)}</td></tr>`,
      )
      .join("") || '<tr><td colspan="4">No matching files</td></tr>';
  more.hidden = list.length <= 6;
  more.textContent = full ? "Show fewer files" : "Show all " + list.length + " files";
}
more.onclick = () => {
  full = !full;
  render();
};
search.oninput = () => {
  full = false;
  render();
};
$("#sort").onclick = () => {
  asc = !asc;
  render();
};
function pick(i) {
  category = i;
  full = false;
  const b = $$(".types button")[i];
  const rail = $(".types");
  rail.scrollLeft +=
    b.getBoundingClientRect().left -
    rail.getBoundingClientRect().left -
    (rail.clientWidth - b.offsetWidth) / 2;
  render();
}
$$(".types button").forEach((b, i) => (b.onclick = () => pick(i === category ? 0 : i)));
$("#reset").onclick = () => {
  search.value = "";
  asc = false;
  pick(0);
};
$(".mode").onclick = () => {
  const dark = $(".window").classList.toggle("dark");
  $(".mode use").setAttribute("href", dark ? "#sun" : "#moon");
  $(".mode").setAttribute("aria-label", "Switch preview to " + (dark ? "light" : "dark") + " mode");
};
render();
const box = $("dialog"),
  video = $("video");
$(".film").onclick = (e) => {
  if (!box.showModal) return;
  e.preventDefault();
  box.showModal();
  video.play().catch(() => {});
};
$("dialog button").onclick = () => box.close();
box.onclick = (e) => {
  if (e.target === box) box.close();
};
box.onclose = () => {
  video.pause();
  video.currentTime = 0;
};
const shot = $(".shot img");
$$(".steps button").forEach(
  (b) =>
    (b.onclick = () => {
      if (b.getAttribute("aria-pressed") === "true") return;
      $$(".steps button").forEach((x) => x.setAttribute("aria-pressed", x === b));
      shot.src = b.dataset.src;
      shot.alt = b.querySelector("strong").textContent + " in Wipey";
      if (!matchMedia("(prefers-reduced-motion:reduce)").matches)
        shot.animate(
          [
            { opacity: 0.25, transform: "translateY(6px)" },
            { opacity: 1, transform: "none" },
          ],
          { duration: 240, easing: "ease-out" },
        );
    }),
);

(() => {
  const svg = document.querySelector("#folder");
  const paper = "#fafaf8";
  const ink = "#151514";
  const back = "M-213 135V-132Q-213-159-186-159H-87Q-74-159-64-149L-38-122H170Q198-122 198-94V135Z";
  const face = "M-213-55Q-213-82-186-82H188Q215-82 215-55V135Q215 162 188 162H-186Q-213 162-213 135Z";
  const logo = "M0 46H54L81 147L108 46H160L112 210H48ZM134 169L161 78L180 148L207 46H256L208 210H146Z";
  let seed = 23;
  const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const dots = [];
  for (let x = -224; x <= 294; x += 8) {
    for (let y = -206; y <= 190; y += 8) {
      const edge = x + 18 * Math.sin(y / 30) + 13 * Math.cos(y / 17);
      const k = (edge - 65) / 188;
      const spread = Math.min(1, Math.max(0, k));
      const side =
        Math.round(Math.max(0, 7.4 - 6.4 * spread + (random() - 0.5) * (1.2 + spread * 6)) * 2) / 2;
      if (random() < spread * spread * 0.82 || side < 1) continue;
      const px = `M${x - side / 2} ${y - side / 2}h${side}v${side}h-${side}z`;
      if (x <= 212 && y <= 162 && y >= -81) dots.push(px);
      else if (x > 212 && y <= 162 && y >= -81 && random() < 0.66) dots.push(px);
    }
  }
  const cross = "M-7 0h14M0-7v14";
  svg.innerHTML = `
    <defs>
      <pattern id="paper" width="18" height="18" patternUnits="userSpaceOnUse">
        <circle cx="1" cy="1" r="1" fill="#c8c8c4"/>
      </pattern>
      <radialGradient id="fade"><stop offset=".54" stop-color="white"/><stop offset="1" stop-color="black"/></radialGradient>
      <mask id="edges"><rect x="-365" y="-290" width="730" height="580" fill="url(#fade)"/></mask>
      <clipPath id="solid"><rect class="scan" x="-400" y="-220" width="400" height="440"/></clipPath>
      <clipPath id="pixels"><rect class="scan" x="0" y="-220" width="400" height="440"/></clipPath>
      <mask id="stamp"><rect x="-310" y="-210" width="620" height="420" fill="white"/>
        <path d="${logo}" transform="translate(-82 -32) scale(.5625)" fill="black"/>
      </mask>
    </defs>
    <rect x="-365" y="-290" width="730" height="580" fill="url(#paper)" mask="url(#edges)"/>
    <g stroke="#93938e" stroke-width="1.4">
      <path d="${cross}" transform="translate(-260 -204)"/>
      <path d="${cross}" transform="translate(260 -204)"/>
      <path d="${cross}" transform="translate(-260 204)"/>
      <path d="${cross}" transform="translate(260 204)"/>
    </g>
    <path d="${back}" fill="${ink}"/>
    <g stroke="${ink}" stroke-width="3" fill="${paper}" stroke-linejoin="round">
      <path d="M-166-62L-148-140 102-176 144-144 159-65Z"/>
      <path d="M102-176L108-137 144-144Z"/>
      <path d="M-112-128L-24-141M-111-120L-44-130" stroke-width="2"/>
      <path d="M-185-62L-178-118 163-103 177-54Z"/>
    </g>
    <path d="${face}" stroke="${paper}" stroke-width="10" fill="${paper}"/>
    <g mask="url(#stamp)">
      <path clip-path="url(#solid)" d="${face}" fill="${ink}"/>
      <path clip-path="url(#pixels)" d="${dots.join("")}" fill="${ink}"/>
    </g>
    <g class="scan">
      <path d="M0-195V195" stroke="${paper}" stroke-width="8"/>
      <path d="M0-195V195" stroke="${ink}" stroke-width="2"/>
      <path d="M-6-204H6L0-195ZM-6 204H6L0 195Z"/>
    </g>`;
  if ("IntersectionObserver" in window) {
    new IntersectionObserver(([entry]) => {
      svg.parentElement.classList.toggle("paused", !entry.isIntersecting);
    }).observe(svg);
  }
})();

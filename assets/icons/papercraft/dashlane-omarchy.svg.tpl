<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Dashlane for Omarchy</title>
  <desc>A padlock in the theme's colors: a dimmed shackle over a body in the main color with a pale keyhole, each with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The padlock on a 24 unit square. -->
    <g transform="translate(88 88) scale(14)">
      <g transform="translate(0 .6)">
        <path d="M7 11V7.5a5 5 0 0 1 10 0V11" fill="none" stroke="{{ icon_shadow }}" stroke-width="2.6" stroke-linecap="round"/>
        <rect x="3.5" y="10" width="17" height="13" rx="3.2" fill="{{ icon_shadow }}"/>
      </g>
      <path d="M7 11V7.5a5 5 0 0 1 10 0V11" fill="none" stroke="{{ icon_edge }}" stroke-width="2.6" stroke-linecap="round"/>
      <rect x="3.5" y="10" width="17" height="13" rx="3.2" fill="url(#main)"/>
      <g fill="{{ icon_paper }}">
        <circle cx="12" cy="15.4" r="2"/>
        <rect x="11" y="15.8" width="2" height="4.2" rx="1"/>
      </g>
    </g>
  </g>
</svg>

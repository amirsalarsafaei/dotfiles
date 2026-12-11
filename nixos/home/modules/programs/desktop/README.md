# Desktop environment

This file describes how the desktop looks, how it behaves, and the rules that keep
it fast and reliable. It covers Hyprland, the Quickshell shell (wallpaper, bar, OSD,
sidebar, widgets board, lock screen) and the theme they share. Keep it in sync
with the code: any change to desktop visuals or behaviour updates this file in the
same change.

The work laptop disables optional personal-leaning feature flags (`custom.packages.*`,
`programs.texlive`, `services.spotifyd`, `custom.vpsBackup`, `custom.fortunes`,
`custom.tmux.tmuxinator`). Zoom, Blender, Discord, general-purpose Wine builds,
TeX Live, TeXstudio, Xournal++, Master PDF Editor, iOS and embedded-device tools,
and media-production tools are disabled there, while `custom.ciscoJabber.enable`
retains its dedicated Wine dependency. Android Studio, ADB (`android-tools`),
LibreOffice, and Spotify remain in the shared desktop alongside development tools,
browsers, work communication, document viewers, and the local AirPods TUI. Super+O
reports when Spotify is not installed. Add individual package exceptions in the
relevant host or private module instead of enabling whole optional categories.

## Aesthetic

Mostly gray and minimal, with small blue/cyan accents, in the style of
r/unixporn.

- **Base:** near-black charcoal (Slate base16 in `home/modules/theme.nix`).
  Surfaces are `ink` (deepest), `raised` (panels) and `line` (hairline borders).
- **Chrome is neutral:** bar icons, text, borders, pills and badges use
  the grays `muted` (base04), `faint` (base03), `fg` (base05) and `fgBright` (base07).
- **Accent only in small doses:** blue (`Theme.blue`, base0D) marks focus and
  progress: the playing-media icon, the charging battery, OSD level bars, and a faint tail on the focused window's
  gray border gradient. No colored glow: window shadows stay neutral.
- **Album-art tint:** while a track plays, `moodd` derives two accents from its
  cover (`Theme.primary`/`Theme.secondary`), moving hues in the banned olive/yellow-green
  and purple bands to the nearest allowed hue. The media progress hairline uses them
  directly; the planet rim, atmosphere and galaxy haze mix them 45% into blue/cyan so
  the sky stays blue; the oceans ignore them and stay theme blue. All fall back to blue/cyan when no art is available.
- **Spotify space is the one branded surface:** Spotify windows get a Spotify-green
  gradient border (`#1ed760` fading to `#1db954`, 3px), and `special:spotify` uses
  larger gaps (36px top and bottom, 64px on the sides) so Spotify floats as a card
  over the dimmed workspace. Its shadow stays neutral.
- **Status colors only for problems:** red (`danger`) for critical battery, hot
  CPU, urgent workspaces and screen sharing; amber (`heat`, `yellow`) for
  warnings, the soon-due agenda item, mic/camera in use and an agent session
  waiting for an answer.
- **Never:** olive, yellow-green, or purple.
- **Fonts:** the bar uses JetBrainsMono Nerd Font at medium weight for both
  text and icons, as Waybar did. Inter is for the OSD, tooltips and wallpaper
  text; Inter Display Light (`Theme.display`) is for the wallpaper clock, with
  tabular digits and the `case` feature so the colon centers on the digits;
  Text containing Persian or
  Arabic script (lyrics, media titles) switches to Vazirmatn through
  `Theme.fontFor`. All Quickshell text uses grayscale antialiasing: Qt's
  default follows the output's RGB subpixel hint and draws orange and blue
  fringes on light text over the dark sky.
- **Shape:** rounded "islands" floating over the wallpaper; radius 14 (11 on
  the compact panel), 1px `line` borders, a faint top-to-bottom `ink` gradient
  with a centered hairline highlight on the top edge. Nothing is blurred by the
  compositor: Hyprland blur is off for windows and layer surfaces, and terminals
  are opaque (Stylix `opacity.terminal = 1.0`).
- **Motion:** short, eased and triggered by events: things move only when
  something changes. Examples: chip widths easing
  when text changes, lyric lines easing up on the wallpaper, the OSD pop, the border-angle
  sweep on focus change, sidebar icon buttons and toggles dipping to `Theme.pressScale`
  while pressed. No endless loops in chrome.
- **Motion must not distract:** anything that changes while the user is looking
  elsewhere must not pull the eye. Ambient content that updates on its own, such as
  the lyrics on the wallpaper, changes color and opacity as a slow, soft fade
  (`Theme.ambient` with the `Theme.drift` curve), so the user looks at it when they
  choose to. Never use snappy, flashing or pulsing changes in ambient surfaces; keep
  quick motion for direct responses to input. The agent critters are the one looping
  ambient element: small moves stepped to their pixel grid, at the wallpaper frame
  rate (5 fps for done and ready critters on the motherboard), only while the desktop
  is visible.
- **Bar motion is context-only:** the bar animates only to show what changed, never as
  decoration: no island entrance, no fades, no press scales, no tooltip effects and no
  pill-shaped hover background. A pressed chip, workspace or tray icon dips by one pixel
  and settles on release for tactile feedback. Two things travel, and both use the same flow: the
  leading edge races to the target while the trailing edge follows, so the shape
  stretches in the direction of travel and settles.
  - The workspace blob moves between dots, thins while stretched, and absorbs each dot
    it covers.
  - Hover is a short blue hairline under the hovered chip or tray icon that glides
    between items inside an island (`panel.hot`, released after 90 ms so crossing a gap
    does not flicker). It jumps in place when entering an island and vanishes on leave.
  - Numbers and dates are an odometer (`Odometer.qml`): only the characters that
    changed roll, up when the value rises and down when it falls, rightmost first
    with a short stagger. Used by the clock and both dates (always up), volume,
    battery, AirPods battery, the agent session summary, and the notification and
    Bluetooth counts.
  - Level icons roll the same way along a declared order (`Chip.iconOrder`): Wi-Fi
    strength, battery level and charging, volume, Bluetooth state,
    AirPods nearby and connected, notification bell, power profile and render mode. An icon outside its order
    swaps in place.
  - Hardware stats (`Stat.qml`: CPU, GPU, memory, temperature) are ambient, so nothing
    travels. Digits are tabular and right-aligned in a fixed-width slot, so the island
    never resizes as values change (only at 100). Only the digits that changed
    crossfade in place (`Odometer.fade`): the old one fades out in `Theme.brisk` while
    the new one fades in over `Theme.calm` after a `Theme.quick` pause. Threshold
    colors fade over `Theme.ambient` with `Theme.drift`: the number goes from `fg` to
    `warm`, `heat` and `danger`, and the icon stays `muted` until the first threshold.
    Above it, the icon fills from the bottom in the threshold color up to the current
    level, easing at the same pace, so a hot thermometer reads like mercury.
  - Sideways text (`Chip.roll` with `sideways`): the keyboard layout and network name
    slide forward. The media title slides forward on next or auto-advance and backward
    on previous. Text is clipped, never faded.
- **Motion tokens:** new animations take durations (`Theme.quick` 120, `brisk` 200,
  `calm` 320, `ambient` 1400 ms) and curves (`Theme.enter` decelerates in, `exit`
  accelerates out, `standard` for state changes, `drift` a gentle ease-in-out for
  ambient fades) from `Theme`. Exits run shorter than entrances, and
  prefer animating opacity, scale, position and color over layout sizes.

## Components

| Piece | File | Notes |
| --- | --- | --- |
| Wallpaper | `quickshell/qml/Wallpaper.qml`, `Scene.qml`, `Sky.qml`, `Pusheen.qml`, `quickshell/assets/pusheen.png`, `quickshell/shaders/horizon.frag`, `crossfade.frag`, `transit.frag`, `pusheen.frag` | `Scene.qml` loads the active scene (see Scenes below) and hands the wallpaper its clock, music level, cover mix, lyrics stage and the ground the critters stand on; the clock block, critters, caption and floating lyrics are shared by every scene. The planet scene (`Sky.qml`) is a live shader: planet limb, a sun that rides higher through the day (hidden at night) and stays close to the limb (about 0.15 screen heights above it at noon, sitting on it at dusk), drawn like an overexposed photo: a strongly limb-darkened disc, an irregular layered corona, a restrained short diffraction starburst tilted off the screen axes, and a horizontally stretched warm aureole near twilight. Around 06:36 and 18:12 the sun swings to the side so a terminator crosses the planet and a soft glow, faintly warm at the core, surrounds it. The moon follows the real synodic phase with the lit side oriented correctly for waxing and waning, a sharp airless terminator broken by texture-derived crater relief, subdued blue-gray earthshine on the dark side, phase-dependent atmospheric halo and a small full-moon opposition brightening. Sunlit shading of the planet warms toward the terminator, fades to a faint moonlit ambient at night, and hazes to blue toward the limb; land is neutral gray scaled by Blue Marble brightness, so deserts read lighter than forest. The sky includes the Milky Way, drifting clouds that cast shadows, oceans in `Theme.blue` that lighten toward `Theme.cyan` over continental shelves and reflect the sky toward the limb, a sunglint modelled as a microfacet lobe with a bright core, kept below clipping so it grades across the water instead of filling it flat white, and slowly drifting wind-roughness patches (a smooth lobe in eco), a faint moonglint on night-side water scaled by the moon phase, a blue glow along the day/night terminator, two faint high-altitude airglow bands on the night-side limb, aurora that reacts to music, meteors, and an occasional satellite that glides across at a steady brightness with a short trace along its orbit. Clock, greeting, Gregorian and Jalali date and a status line (host, workspace, eco/dusk when active, sun while up, moon phase name and illumination) overlay the bottom left under a tight ink shadow, over a soft elliptical `ink` scrim (an inline radial gradient with no offscreen blur) that keeps the text readable on sunlit land and cloud. A small sleepy Pusheen sits at the bottom right of both scenes, smaller and dimmer on the motherboard (the artwork is `quickshell/assets/pusheen.png`, recolored at runtime from the live theme by `quickshell/shaders/pusheen.frag`, with a drawn orange Claude spark): its coat is a blue-tinted slate with a soft vertical shade and muted blue cheeks, it sways and breathes slowly while the wallpaper is live, drifts small Z's from its head, and shows a random sleepy meow quote every half minute or so whether or not Telegram is open; a left click opens the fatemetmhr chat in the native Telegram app, or in Telegram Web on the work laptop (`tg://resolve?domain=fatemetmhr` there, `web.telegram.org` at work); it is hidden while the widgets board is open. Album art: while music plays, the cover fades into the sky behind the planet (feathered edges, gently tone-mapped and darkened in the middle where lyrics sit, cut off by the limb and lit over by the atmosphere) inside a wide, heavily blurred color bloom from the same cover that breathes slightly with the music; it crossfades with a slow settle on track change. A small title · artist caption rides with the cover: it fades in and out with it, sits in the same place above the lyrics area whether or not lyrics are available or synced, and crossfades to the new text on track change; it also shows while floating lyrics are on without a cover. Floating lyrics (synced tracks only): centered over the cover under that caption, with a soft shadow for contrast; the current line eases up in scale and takes the album accent while the others fade by distance; color and opacity changes fade slowly (`Theme.ambient` with `Theme.drift`) so a new line does not catch the eye. The sun never sits behind the cover or lyrics: while either shows, a sun whose arc would pass behind them waits beside the nearer side (clear of the cover and the lyrics width, accounting for workspace pan), glides across in about a second and a half when the day passes the middle of that stretch, and eases back to its real position when they fade; the planet lighting and critter shadows follow the moved sun. The Earth texture packs Black Marble city lights, clouds and Blue Marble terrain into one image (`quickshell/assets/CREDITS.md`); monitors taller than 2000 physical pixels load a 16384-wide version (`earth-16k.jpg`, about 250 MB of GPU memory with mipmaps) while the laptop panel keeps the 8192-wide one; where the globe is magnified (4K) it is sampled bicubically with fine procedural grain on land and cloud edges, near the limb it uses manual anisotropic taps, and daytime terrain gets sun-directed relief shading from the terrain channel. |
| Motherboard scene | `quickshell/qml/Motherboard.qml`, `Die.qml`, `quickshell/shaders/die-core.frag`, `Telemetry.qml`, `Shroud.qml`, `quickshell/shaders/board.frag`, `dimms.frag`, `fans.frag`, `hw-probe` in `quickshell/default.nix` | A generic ATX board drawn like an anime cel-shaded (lilToon-style) illustration, with no sky, horizon or time of day. It sits on a dark navy case tray with a dot grid and soft light shafts. The view is a 2.5D oblique top-down: every part has a lit top face, a cool blue front face with a darker contact band, a crisp ink outline, a thin rim light in the mood accent on its right edge, hard-edged cool cast shadows down and to the right, and diagonal glint streaks on metal and glass. Layout follows a real board: the EPS 8-pin with sleeved cable and input polymer caps at the top left, an L-shaped VRM (finned heatsinks over the MOSFETs, chokes beside them, solid polymer output caps between the chokes and the socket), an AIO pump head with its tubes running off the top edge, four DIMMs with light bars, the Q-code display with debug LEDs and power/reset buttons at the top right, the 24-pin with a sleeved cable leaving to the right, a USB 3 header, the M.2 SSD with controller, DRAM and two NAND packages, the CMOS coin cell with its 32.768 kHz crystal, the clock generator with its crystal, the audio codec inside a dashed isolation line, decoupling MLCCs clustered around the socket, DIMMs and M.2, mounting holes and procedural traces with vias. The rear IO shroud carries USB, audio and, in the lowest slot, RJ45 ports past the board edge, and its top is a tall display for the day (`Shroud.qml`): the date with the weekday and the Jalali date, the month grid with Monday first, Friday tinted and today filled in the accent, then today's pending events (time, a countdown or end time, and the title; the bar and time are in the accent while running, `heat` within 15 minutes and `warm` within the hour) and the due vault tasks (overdue ones `warm`). Past events and those marked done with `agenda-os done` drop off; the list shows as many rows as fit and counts the rest. It reads the same `agenda-os` cache as the bar and redraws only when that file changes or the minute ticks. Below the display an accent LED line and a vent row. A vertical-mount GPU floats in front of the lower board with its fans facing the viewer. Live data: the pump LCD shows the short CPU model with its core makeup (`2P+8E` on Intel hybrids, `12C/24T` otherwise), temperature (thresholds fade `fg`, `warm`, `heat`, `danger`), an illustrated die floorplan (`Die.qml`), clock, CPU % and load average. The floorplan is built from the topology `hw-probe` reports per thread (core, P/E kind, L2 and L3 cache ids and sizes), so it follows the real chip: on Intel the Xe iGPU with its subslices and EUs on the left, the P-cores on the ring next to E-core clusters of four around their shared L2, an L3 slice under each ring stop, the system agent (display, media, IPU, TBT4, IMC) on the right and the LPDDR5 PHY along the bottom (t14, i7-1355U: 2 P-cores and 2 clusters of 4 E-cores, 12 MB L3, 96 EU); on AMD one block per L3 domain with cores in a grid of up to four columns above its L3, the XDNA NPU and the RDNA iGPU on the right and a generic memory interface along the bottom (g14, Ryzen AI 9 HX 370: a Zen 5 CCX of 4 cores with 16 MB L3 and a Zen 5c CCX of 8 cores with 8 MB L3, 16 CU). AMD has no `cpu_atom` list, so `hw-probe` marks a core efficient when its `cpuinfo_max_freq` is under 85% of the fastest core's. Each core tile fills from the bottom with its load (P-cores `cyan`, E-cores `blue`, `heat` above 85%), with one pip per hardware thread, and the iGPU block tints with GPU load; the four DIMM light bars (`dimms.frag`) are ladders of 12 LED segments that light from the bottom to the share of memory in use, all to the same height like interleaved channels; each lit segment is cel-shaded (a flat body, a lighter key band left of center, a darker foot in the same hue), the stack brightens toward the top, the topmost lit segment carries a bright cap and dims in its own hue for the remainder, unlit segments stay faintly outlined, the lit run spills a two-step glow onto the heat spreader; they turn `warm` above 80% and `danger` above 92% (page cache is not shown); the heat spreaders have brushed rails and a recessed diffuser channel; the Q-code shows the CPU temperature (`Er` on a lock-screen alarm); the board's discrete LEDs are flat tinted bodies with no halo; VRM phase LEDs follow CPU load on AC or package watts on battery; the two square RJ45 LEDs follow receive (orange) and send (green) traffic, the SSD LED and NAND glow follow reads and writes, and a VU row by the codec follows the music. The GPU fans stay still below 15% GPU load (labelled `0 db`) and otherwise spin with it. `fans.frag` draws all five in one pass: the blades get an analytic motion blur over their travel during half a frame, and the step shown per frame is capped at 0.4 of the blade pitch, so the 11 blades never alias into standing still or turning backward. Past that speed they smear into a disc and speed arcs fade in. Blades darken toward the hub, catch more light on the side facing the key light with a small fixed sheen there, and are joined at the tips by a ring. Each fan sits in a lit ring whose brightness follows GPU load, with a bright comet that runs around it at a pace set by the fan speed and stops with the fans. A cel-banded heat glow surrounds the pump above 55 °C. Silkscreen labels and the leader-line callouts (board vendor and model, BIOS, NixOS generation; network receive and send rates beside the RJ45 with arrows tinted like its LEDs, placed left of the board clear of the critter bubbles; DIMM slots, `cpu_fan` rpm, VCORE phases, DDR use, M.2 model and throughput on the GPU's top band after the GPU readout, where the critters standing on that edge cannot cover it, battery, GPU driver, PCI ID, load and clock; rates are in bytes, `B`, `KB` and `MB`) are text overlays whose changed glyphs crossfade on the board clock. Album art plays on the pump LCD (cover over a masked blur of itself). While lyrics show, the die floorplan and readouts fade out, the sharp cover fades to its darkened blur, and the lyrics sit centered on the LCD in three rows sized to it (`lyricsStyle`, read through `Scene.qml`; the planet keeps its five larger rows), and the album accent spills around the pump in stepped cel bands. Clicks: the GPU spins its fans up; a DIMM takes a cosmic-ray hit (also every few minutes on its own outside eco): the struck segment of one light bar flashes, two ripples step outward segment by segment along that bar and the bar surges briefly, while the DDR readout glyphs turn into an ECC correction line for a few seconds; the IO shroud display runs `agenda-os show`; the power button or the CMOS coin replays a POST code sequence on the Q-code and flares the pump ring, power ring and GPU strip; each click leaves a short star sparkle. The critters stand along the GPU's top edge at 1.7 times their planet size (`critterScale`), so they stay visible against the dense board. They never stand past the GPU's left end (`ground.left`), so none floats over the clock. The edge carries the accent LED strip, and their shadows lean right from the fixed key light. The status line adds the kernel, NixOS generation and uptime. |
| Coding agents | `quickshell/qml/Agents.qml`, `Critter.qml`, `AgentsPage.qml`, `wall-agents` in `quickshell/default.nix`, hooks in `development/claude-code.nix` | Each Claude Code or discovered Codex terminal session is a small pixel critter standing on the planet limb (on the motherboard scene, along the GPU's top edge), tilted to the surface, over a soft contact shadow, under a speech bubble with the session title (or project) and its status and age: working (blue tint, bobbing and typing while bits rise), planning (cyan, plan mode: looks up and thinks in dots), asking (amber, waves under a "?" for a permission prompt, a question or plan approval), done (lavender, asleep with drifting z's), ready (green, breathing and now and then glancing aside) and error (red, x eyes). Every critter has a highlight in each eye and soft blush cheeks; when a working or planning session finishes it throws both arms up with happy `^ ^` eyes for a moment. Hovering the critter itself pets it: a small hop, happy eyes, brighter cheeks and a pixel heart that floats up once. A session's realm comes from its wrapper's `runtimeEnv.CLAUDE_VARIANT_REALM` in `development/claude-code.nix` (work: `work-claude`, `glm-claude`, `deepseek-claude`; personal: `personal-claude`, `personal-deepseek-claude`), else from a cwd under the configured work directory or `~/personal`. Work sessions carry a leather-brown briefcase and wear a small blue tie, and show a briefcase in the bubble; personal ones wear blue-gray headphones (rounder cups with a light that turns on while music plays) and show a house; sessions with neither realm get neither. Personal critters are the cutest: they blush more, and while a player is playing a ready one dances with happy eyes (bobbing on the beat at about 120 BPM, a bigger bob when the music is louder, swaying and raising alternate arms) with music notes floating out of both cups in the album accent, and a done one sways gently in its sleep with a note between the z's. The model behind a session (`breed` in `Agents.qml`, from the variant name) adds its own gear: GLM sessions (`glm`) have an antenna with a ball tip that lags behind the body, wobbles on hops and glows in the status color while active; DeepSeek sessions (`deepseek`, `personal-deepseek`) are little whales: in every state a whale tail with a forked fluke curls up from the lower back and flaps with the status (briskly while working, eagerly while asking, slowly while planning, gently while ready, on the beat while dancing, resting low while asleep or erroring, wildly when whipped), and they puff a cyan water spout every few seconds while idle (smaller and rarer while asleep) and type round bubbles instead of square bits; Codex sessions have a dark terminal visor with a cyan rim and cyan eyes; Claude sessions have no extra gear. Hover adds the variant, todo progress, the zellij session and tab, and tool and subagent counts. The contact shadow is a radial-gradient ellipse (no offscreen blur) centered just below the feet: it shrinks and fades while the critter hops, bobs or walks, and while the sun is up it stretches away from the wallpaper sun, longer around twilight; at night it stays centered. The bubble has a tight ink drop shadow and the islands' centered hairline highlight on its top edge. Its fill takes a faint wash of the status color and its border a stronger one (strongest for asking and erroring sessions); the status word and the status dot are in the status color, the age and realm icon are gray with a wash of it, and the activity is a lighter gray. An unknown Codex status uses muted gray. Done and ready bubbles keep a faint border in their status color and dim to 80% until hovered, so active sessions stand out. A session with a todo list shows its progress as a 2px hairline along the bubble's bottom edge in the status color; it eases slowly (`Theme.ambient`, `Theme.drift`) as items complete and fades out once every item is done and the session is no longer working, planning or asking. Each running subagent (up to three) is a half-size helper critter that hops out from behind its session's critter to a spot beside it, bobs and types, looks toward it, flinches with it when whipped, and hops back in when the subagent stops. The critters gather at the top of the planet, work on the left and personal on the right with a wider gap between the groups, and walk aside while album art or lyrics show: work to the left of the art, personal to the right. Neighbours stand a full bubble width apart while the arc has room; when one side runs short the group shifts toward the other before it squeezes together. Where it is shorter, the wallpaper packs the bubbles side by side in screen space so they never overlap: each keeps a fixed slot, slides sideways toward free space (at most far enough that its tail still sits under the bubble, pointing at its critter), rises over any higher neighbour it covers with a hairline stem down to its own critter, and stays clear of the screen edges and, while album art or lyrics show, of the lyrics area. Sessions claim slots by priority: asking and erroring first, then working and planning, then ready, then done, the most recent status change first within each. The slot narrows to three quarters of the full width only when that shows more asking, erroring, working or planning sessions. Sessions without a slot fade their bubbles out slowly (`Theme.ambient`) and show them again on hover; bubbles slide to new slots at the critters' walking pace. Clicking a critter swings a pixel whip at it from the upper right, drawn above every bubble: it cracks on the head ("crack!" and sparks), the critter winces with `> <` eyes, jumps, flails both arms and sweats a drop, and the pane opens at the hit. A critter with no known pane shakes instead. The sidebar's agents page (Super+C or the robot button in the sidebar header) lists the same sessions grouped by realm, each with its status, age, activity, variant, place, tool counts and todo progress. It preselects the first asking session, else the first erroring one, else the first. ↑/↓, j/k or Tab move the selection, Enter, → or l opens the pane, 1–9 open the Nth session directly, ←, h or Backspace go back to the dashboard, and Esc closes it. Hovering a row selects it and clicking opens it. The selected session's critter on the wallpaper shows its hover look (details and a lit border) while the page is open. A session with no known pane shakes its row instead of opening. Async hooks in every Claude variant and hooks in `antigravity.nix` write `$XDG_RUNTIME_DIR/claude-agents/state.json` (a user tmpfiles rule creates the directory before any sandbox starts); `wall-agents live` recognizes `claude`, `codex`, `agy`, their prefixed wrappers and sandbox wrappers, including commands inside bubblewrap. Closed or reused panes lose their old session. Codex bubbles and sidebar rows use the thread title and program status reported by Zellij, including the reason Codex is waiting for input. A Codex pane with no reported status shows unknown. Discovered Claude and Antigravity panes show ready until their first hook update. A single shared probe runs when the picker opens and every 5 s with Codex panes or 30 s otherwise (twice those intervals in eco) while the bar, sidebar or desktop is visible and the user is active, including when no Claude hook entries exist. It also runs when tracked sessions change or the desktop becomes visible. Matching never pairs entries from different agent families (`claude`, `codex`, `agy`). Entries without pane data (sessions launched before the hook recorded it, or outside zellij) are paired with a live `claude` pane by session title, then by a working directory no other pane shares; unpaired ones show "pane unknown", cannot be opened, and drop off after an hour idle. |
| Bar | `quickshell/qml/Bar.qml`, `Chip.qml`, `Stat.qml`, `Workspaces.qml`, `Tip.qml` | Three islands: left, center and right. On the motherboard scene (`panel.tech`) the islands become flat cel-shaded parts in the wallpaper's style, with no gradients, bevels or glare: 10 px corners (8 px compact), a 2 px ink outline, a flat slate top face with a lit hairline and a small two-stroke glint at its top-left corner, a solid blue front face showing below the bottom edge, a hard ink cast shadow offset 2 px down and right, and a cyan rim light on the right edge. The panel window is 7 px taller than its exclusive zone (6 px compact) so the face and shadow hang into the window gap. The center island holds an inset screen: black glass with a faint cyan edge under a hard 2 px top shadow, with the day-progress hairline inside it. The hardware stats sit in the same kind of inset well. One bold cyan trace with an ink casing joins the islands through each gap, from a cyan via to a blue via, jogging 45° in the middle when the gap is at least 40 px. Chips, stats and tray items get 7 px corners (6 px compact), separators become small dots, workspace dots become rounded pads, the active workspace is a flat cyan keycap with an ink number over a darker lip (a cyan outline while the workspace is empty), and the hover mark turns cyan. The planet keeps the rounded glass islands and none of the board parts. All of it is static: no timers, animations or offscreen layers, and the traces rebuild their geometry only when an island resizes. |
| OSD | `quickshell/qml/Osd.qml` | Bottom-center pill for volume, mic, brightness, keyboard layout, AC plug/unplug and render mode. |
| Sidebar / widgets board | `quickshell/qml/Sidebar.qml`, `Board.qml` | Super+D, and clicks from the bar. Quick settings include network, Bluetooth, silence, night light, caffeine, focus mode, microphone mute, cover art and floating lyrics; focus state follows the keyboard shortcut and microphone mute talks directly to PipeWire. The board's month calendar shows the Jalali day under each Gregorian day (the short Jalali month name on its 1st) and the Jalali month span beside the Gregorian month in its header. |
| Lock screen | `quickshell/lock/shell.qml`, `Scene.qml`, `Frost.qml`, `AuthField.qml`, `quickshell/shaders/sheen.frag` | The active scene at full brightness, with no blur or dimming, panned to the monitor's active workspace so it matches the desktop wallpaper. The lock loads the same `Scene.qml` as the wallpaper, so both share one copy of each scene's shader wiring. Textures load asynchronously, so the lock shows `ink` at once and the scene fades in when ready. Left: greeting, a large ExtraLight clock with odometer digits and a vertical sheen from `fgBright` to the album accent (`sheen.frag`), accent colon dots, Gregorian and Jalali date, up to three upcoming agenda events, and the password pill, all over a soft elliptical `ink` halo for legibility. In the pill each typed character fades in one dot in place while the caret glides after it; dots already shown never re-animate, nothing pops or overshoots, and the placeholder fades rather than blinking. The fingerprint hint and icon stay put while the reader restarts between attempts. Bottom left: a stats island (host, battery, CPU, memory, temperature, uptime, moon phase). Bottom right: a media island (cover, title, controls, progress hairline) while a player exists. Floating lyrics follow the `floatingLyrics` preference; the lock passes their reveal to the scene (`lyrics`) and takes the lyrics stage and width from it, so the sun steps aside for the cover and lyrics as on the wallpaper and the board centers them on its pump LCD. The islands are frosted glass (`Frost.qml`: a blurred copy of the sky under an `ink` tint and a top hairline). The sky reacts: while the field holds input the atmosphere eases a little brighter and settles back when it clears (one smoothed level, never a per-keystroke pulse, which flickers), a wrong password flashes the rim `danger` (fading through gray, never purple) and shakes the pill, and unlock flares the rim while the widgets drop away. The unlock itself is held when the screens were just woken: an external output re-enumerates and keeps modesetting for a few seconds after dpms on (the dpms scripts stamp `$XDG_RUNTIME_DIR/dpms.state`), and Hyprland 0.56.2 drops an ext-session-lock unlock that lands inside that window — on 2026-10-21 the 800 ms stability gate released the unlock into the LG HDMI re-add's modeset storm, the panel wedged on a pending page-flip and the session stayed locked with no locker for eight minutes. When the screen set changed since the dpms transition or an external output is present, the unlock fires only once the set has been stable for 4 s and the dpms transition is at least 4 s old, capped at 12 s; with only the internal panel and a quiet set it unlocks immediately. The lock then quits only on the compositor's confirmation (`WlSessionLock.secure` drops, which quickshell 0.3.1 does emit on unlock — the `locked` change signal is broken until quickshell#1230's fix ships): confirmation starts a 500 ms finish timer for the flare, and a 5 s watchdog exits 3 while still unconfirmed, which makes the wrapper fall back to hyprlock so a dropped unlock costs one password entry instead of a black locked screen. Falls back to hyprlock if Quickshell fails to start or exits unconfirmed; the fallback retries up to five times, one second apart, because a single attempt can die inside the same output re-enumeration and leave the session locked with no locker. |
| Keyboard OLED and backlight | `services/desktop/azoth-oled/default.nix`, `azoth_oled/` (`hid.py` link, `panel.py` display state, `engine.py` loop, `scenes.py`, `director.py`, `lights.py`, `sources.py`) | One user service (`azoth-oled`) drives the ROG Azoth's 208×64, 16-grey OLED and its per-key RGB, since the keyboard takes one writer at a time. **OLED:** big, glanceable pixel art in the motherboard scene's cel style at about 2.5 fps. Text uses Spleen 5×8 and 6×12 (converted from BDF at build time); non-ASCII text such as Persian titles falls back to Vazirmatn, shaped right to left; symbols and emoji are dropped. Four pages, chosen by relevance rather than a timer: **board** (data first, no pictograms: `cpu N%` over a 96-second CPU history area chart with a dotted 50% guide that runs into a die map of the CPU: P-cores as large tiles split into one column per thread, E-cores in their 2×2 L2 clusters, each cell filling from the bottom with its load and brightening as it fills; on the right, `temp` beside seven-segment digits that blink at 90 °C (the label lights up at 85 °C), then `gpu` and `ram` rows with right-aligned percentages over 20-segment meters), **agents** (up to six critters from `$XDG_RUNTIME_DIR/claude-agents/state.json` on the GPU edge with a running LED strip, named by project and animated by status like the wallpaper's: working bobs and types with rising bits, planning thinks in dots, asking hops and waves under a blinking `?`, done sleeps with drifting z's, ready glances aside, error blinks with a `!`; work critters wear a tie, personal ones headphones, GLM gets an antenna, DeepSeek a whale tail; a one-line count below; only sessions whose zellij pane still runs a Claude or Antigravity variant (`*-claude` wrapper, `claude`, `agy`, or `agy-sandbox`) are shown, checked like `wall-agents live` when the set of sessions changes and every 30 s (the service needs `$XDG_RUNTIME_DIR/zellij` writable for `zellij action`; if the check fails it is skipped rather than hiding every session); entries without pane data drop off after an hour idle, and done and ready sessions idle over two hours are left out), **music** (while `lyrics/line.json` reports a player: `class` `playing`/`paused`, or its `playing` flag, which lyricsd sets for the active player even when the track has no synced lyrics, so instrumental tracks still count: a vinyl with a fixed glint whose label spins, a tonearm that lifts on pause, title, artist, the synced lyric line, and a VU row fed by cava) and **focus** (a tear-off calendar square with the Jalali month and day, the app class and window title from the Hyprland socket, the weekday and workspace, a doubled-pixel clock with a blinking colon, a seconds hairline under it and a pulse sweeping the bottom edge). Each page scores its relevance every second: an asking or erroring session wins within 4 s and holds until answered; a new track holds music for 20 s; playing music beats working agents, which beat the board; the board rises with sustained CPU load and at 85 °C; otherwise the board is home. A non-urgent switch needs 45 s on the current page and a clear margin; after 90 s on one page the runner-up shows for 60 s. Pages slide in. Long text scrolls after a pause. The frame shifts one pixel every two minutes against burn-in. **Backlight:** about 18 fps between OLED packets: a slow blue-to-cyan wave from `base0D` and `base0C`, comets running along the rows faster with CPU load, a warm tint above 80 °C; while music plays, a cava spectrum replaces the wave, comets and tint (16 bands laid over the keys' physical positions, each normalised against its own recent peak so the quiet middle bands move too, bars rising from the bottom row over a near-black floor in a fully saturated hue ramp between the two `mood` album colors, or the theme blue and cyan when the art is grey, falling peak caps, a faint floor flash on each kick, and full brightness instead of `AZOTH_RGB_BRIGHTNESS`); cava is spawned only while music plays and restarted after a 2 s backoff, with a `cava-exited` log line, if it dies, so a PipeWire restart or a Bluetooth sink change no longer leaves the lights on the wave until the service restarts; in both modes a ripple from each pressed key (read from the keyboard's own key reports, positions only; `custom.azothOled.ripples`), and Esc pulsing `warm` while a session asks or `base08` on an error. `custom.azothOled.lighting = false` leaves the backlight to the firmware. **Protocol:** the vendor `0xFF00` hidraw interface with no report-id prefix when cabled. OLED frames use the music-name bitmap channel (`0x67`), which redraws without blanking; the `0x61` image upload blanks the panel during every transfer and is not used. Backlight frames are `C0 81 <n> 00` plus `id r g b` entries, 15 per report, acknowledged with `c0 82`. Nothing is ever committed with `50 55`, so the keyboard's stored OLED content and lighting return after a replug. Firmware rules the daemon is built around: the panel shows `0x67` frames only after `69 00 00 00 01` arms it, and arming an already lit panel flashes it black, so the daemon arms only on start, wake, reconnect, or after more than 1 s without a frame (about 2 s without frames drops the firmware back to its ROG animation, after which frames are acknowledged but not shown); an arm less than 2 s after `69 … 00` leaves the panel black, so wake waits 2.5 s after switching off; the panel redraws only in an idle gap after a frame, so each frame is followed by at least 100 ms without frame traffic (backlight packets go out during the transfer and after the first 60 ms of the gap). A restart is seamless: the service never switches the panel off when it stops, and `handover.json` in its runtime directory carries the panel state, the last frame time and the page, so a successor that starts within 0.9 s keeps streaming without re-arming, and one that starts after a switch-off waits out the 2.5 s. The panel and backlight switch off (`0x69` and an all-black frame) after 600 s idle through a hypridle listener (`azoth-oled ctl idle on|off`; `SIGUSR1`/`SIGUSR2` still work) and before sleep through a logind delay lock. Every command waits for its acknowledgement before the next goes out. Failures climb a ladder: six failed uploads reopen the device, twelve after a reopen, an `EPIPE`, or three I/O faults in a minute reset the USB device through `/dev/bus/usb` (at most once a minute; `hosts/profiles/desktop.nix` tags the Azoth's USB node `uaccess`), and a vanished device is rescanned every 2 s. The device node is held with `flock`, and a node that already carries another program's traffic is left alone. A watchdog thread exits the process when the loop stalls for 30 s and `Restart=always` brings it back (no `Type=notify`: `READY=1` never reached the user manager from inside the unit's sandbox, so every start timed out after 90 s). The service logs state changes once rather than per attempt, writes `status.json` every 2 s (`azoth-oled status`) and a stats line every 10 minutes, and takes requests on the `control` datagram socket (`azoth-oled ctl idle on|off`, `ctl page NAME [SECONDS]` to pin a page, `ctl rearm`). The build runs pyflakes and `compileall` over the package. |
| Preferences | `quickshell/qml/Prefs.qml` | Persisted toggles (`albumArt`, `floatingLyrics`) in `$XDG_STATE_HOME/quickshell-prefs.json`, plus the `scene` the login session wrote there, which Quickshell only reads. |
| Render policy | `quickshell/qml/Perf.qml` | Decides when effects run (see Performance). |
| Hyprland look | `hyprland.nix` | Borders, shadows, animations, layer rules, hyprtasking overview. Blur is disabled. The config is Lua (`configType = "lua"`, written to `~/.config/hypr/hyprland.lua`); the `.conf` format is deprecated and Hyprland 0.57 drops it. |

### Bar layout

- **Left:** dashboard button, this monitor's workspaces (flowing pill with
  number = active, dots = others; hover lists window titles; scroll switches),
  notifications (click opens the center, right-click toggles DND), coding-agent
  sessions (only while any exist: counts of asking, error and working sessions, or
  the idle count when none is active, and just the total on the compact panel; the
  robot icon takes the most urgent status color and the chip fills amber while a
  session asks or red on error; hover lists each session with its status and age;
  click toggles the sidebar agents page, right-click opens the first asking or
  erroring session's pane), Hyprland submap, agenda (click opens the widgets board and its full todo list, middle-click done,
  right-click connect; hover lists today's events with a state dot, blue while
  running and amber within the hour, past and done ones dimmed, a countdown on
  the next one, then open todos including undated and future tasks), audio visualizer (only on AC), media controls (click
  play/pause, right-click next, middle-click previous, scroll changes track),
  the tray last (folded to a count on the compact panel; hover unfolds it to the
  right), and a 2px progress hairline along the island's bottom edge. Lyrics live on
  the wallpaper and in the sidebar, not in the bar.
- **Center:** Jalali date, bold clock, Gregorian date, with hairline
  separators and a subtle day-progress hairline along the island's bottom edge.
  The clock sits at the exact center of the monitor. The dates show
  only while they fit around the centered clock without touching the left or right
  island, so on the compact panel the clock stands alone (its tooltip still has
  both dates). If even the clock cannot stay centered it slides into the free gap,
  and the whole island hides when the gap is narrower than the clock.
- **Space budget:** the left island only gets the room left of the centered clock
  (or less, when the right island leaves the clock less room). The agenda text
  shrinks to fit it and falls back to its icon, so islands never overlap. Island positions come from their
  target widths, not the animated ones, so a stalled animation cannot leave
  them overlapping. The tray counts toward the left budget at its folded width, so
  unfolding it on hover does not reflow the agenda.
- **Right island stays narrow:** the right island is the only one that can push the
  clock off center, so notifications and the tray live on the left. On the t14
  panel (1280 px logical) the usual right island (network, work network,
  Bluetooth, battery, power profile, volume, four stats, layout, render mode,
  power) is about 485 px: the dates fit with about 20 px to spare, and the clock
  stays centered with about 105 px to spare. The AirPods chip alone (about 50 px) folds
  the dates; AirPods, caffeine and a one-icon privacy indicator together still keep the
  clock centered. New right-island chips must fit inside that margin.
- **Right:**
  - privacy indicator (appears only while the mic, camera or screen share is in use)
  - network (tooltip shows up/down speed)
  - Defguard shield on both desktops. It brightens when connected. Wide panels
    show the first active connection name, `off` when disconnected, or `?` when
    status is unavailable. Hover lists every active connection and its interface.
    Click opens Defguard to connect, complete MFA or disconnect.
  - On the work laptop the shield also carries the NetBird glyph. It turns amber
    when login is needed. Hover shows NetBird's state, address and peer count.
    Right-click disconnects NetBird or opens `netbird up` in Ghostty.
  - On the personal desktop, other `tun`, `tap`, `ppp`, `wt` and `wg` tunnels
    keep their dashboard shortcut. Tunnel interfaces are excluded from network speed.
  - Bluetooth (right-click toggles it)
  - AirPods (only while airpods-tui sees them): the lowest pod or headphone battery;
    an outline icon and grayer text when they are only nearby (seen over BLE, not
    connected here); yellow at 20% or less, red at 10% or less; the tooltip lists
    the model, left, right and case; click opens `airpods-tui` in Ghostty.
    Press `l` to keep audio on the laptop for the current AirPods connection,
    or `p` to release the AirPods for use on the phone.
  - caffeine (on the compact panel only while on; the sidebar Caffeine toggle
    turns it on)
  - battery (tooltip shows time left, watts and health)
  - power profile (click cycles)
  - volume (scroll to change, right-click mutes, click opens pavucontrol)
  - hardware stats in an inset `ink` well with a hairline border: CPU, GPU,
    memory and temperature, always all four (GPU only when `bar-probe` finds a
    counter). Thresholds: CPU and GPU `warm` at 60% and `heat` at 85%; memory
    `warm` at 75% and `heat` at 90%; temperature `warm` at 70 °C, `heat` at 75 °C
    and `danger` at 80 °C, which also tints its cell red. The CPU tooltip adds the
    load average and the memory tooltip the used and total GiB. The compact panel
    drops the `%` signs
  - keyboard layout (click for next layout; no icon on the compact panel)
  - render mode (click cycles auto → eco → full)
  - power drawer (hover to open; click locks, right-click suspends; double-click
    log out, reboot or shut down)
- The panel named by `hyprland.compactOutput` (t14: `eDP-1`) gets the tighter
  sizing and the compact folds above, which keep the right island narrow
  enough for the clock to stay at the exact center.

### Workspace overview (Super+Tab)

hyprtasking shows a 3x3 grid of workspaces:

- **Right-click** a workspace to go to it (`select_button = 0x111`).
- **Left-drag** a window to move it to another workspace (`drag_button = 0x110`).
- **Press the key on its label** (`1`–`9`) to jump from the keyboard.
- **Super+Ctrl+H/J/K/L** slides to the neighbouring grid workspace, with or
  without the overview open: the keyboard twin of the five-finger swipe
  (`move_fingers = 5`). The four-finger swipe is the twin of Super+Tab.
- **Super+Tab again** closes the overview.

### Multiple monitors

Each monitor has its own workspaces, like awesome or dwm. `workspace-split`
(in `hyprland.nix`) does this without a plugin (hyprsplit's C++ plugin does
not build on the pinned Hyprland):

- **ID ranges:** monitors are ordered with the laptop panel (`eDP*`) first,
  then by output name. Slot `i` owns workspaces `10*i+1` to `10*i+10`, so the
  panel gets 1–10 and the first external monitor gets 11–20. The bar shows
  each one's local number (1–10).
- **Super+1–5 / Super+Shift+1–5** focus or move to workspace N on the focused
  monitor; nothing jumps to another screen. Super+Ctrl+N/P and Super+scroll
  cycle through the focused monitor's occupied workspaces.
- **Hotplug:** `display-watch` runs `workspace-split home` on startup, monitor
  add/remove and config reload. It adds
  `hl.workspace_rule({ workspace = ID, monitor = NAME })` rules through
  `hyprctl eval` and moves each workspace back to its owning monitor. When a monitor goes
  away, Hyprland moves its workspaces to the remaining screen (reachable with
  Super+Ctrl+N/P); they go back when the monitor returns.
- **Modes:** the only startup rule is a wildcard `preferred`, so every monitor
  comes up at its EDID preferred mode rather than whatever mode offers the
  highest refresh rate (which can be a low one like 800x600). A host pins
  outputs with `hyprland.monitors.<output>` (`mode`, `position`, `scale`,
  `bitdepth`, `cm`), emitted as per-output rules after the wildcard; Hyprland
  merges rules per output, so a second wildcard rule would silently override
  the first. `<output>` may be a port name or a `desc:` substring matched
  (case-insensitively, same as Hyprland) against the monitor's description, so
  the pin targets the physical display rather than the port it happens to be
  plugged into; `display-lid` and `display-menu` resolve `desc:` pins and
  preserve `bitdepth`/`cm` the same way, so arranging displays does not undo
  the pin. g14 configures its internal OLED `eDP-1` with `bitdepth = 10` and
  `cm = "auto"` so fullscreen auto-HDR works without a 10-bit gamut error, and
  pins its external Xiaomi `DP-9` to `3440x1440@120` because that panel's EDID
  preferred mode is 50 Hz and 144 Hz makes the driver subsample chroma on that
  link and the panel goes gray. t14 pins `desc:LG Electronics LG Ultra HD` to
  `2560x1440@60` because that panel's EDID preferred mode is 4K@30 and the link
  cannot carry 4K@60.
- Super+Alt+←/→ and Super+Ctrl+←/→ still move or swap whole workspaces across
  monitors; the next `home` run (replug or reload) puts them back.

## Scenes

The wallpaper and the lock screen draw one of two scenes: `planet` (the default) and
`motherboard`. The names live in `quickshell/scenes.nix`.

- **Nix default:** `custom.desktop.scene` in the Home Manager quickshell module.
- **Login:** the greeter lists one session per scene (`Hyprland · planet`,
  `Hyprland · motherboard`, built in `hosts/profiles/greeter.nix`). Each one writes the
  scene into `${XDG_STATE_HOME:-~/.local/state}/quickshell-prefs.json` and then starts
  the usual uwsm Hyprland session.
- **Runtime:** none. The scene stays fixed for the whole session; log out and pick the
  other session to change it. `quickshell -c shell ipc call scene status|list` only
  reports it.
- **Sky modes** (the dusk, night and day keys) belong to the planet. On the board
  they have no visible effect, and the status line does not show them.

## Performance

The t14 runs on battery with an Iris Xe iGPU, so any GPU work that keeps
running while nothing changes drains the battery.

- **Ghostty:** the cursor smear keeps custom-shader redraws active for 500 ms
  after cursor movement or focus regain, then stops. The package patch in
  `overlays/ghostty-idle-animation.patch` gates Ghostty 1.4's shader wake deadline;
  Kitty image animations keep their own update deadlines.
- **When the wallpaper animates:** only while the desktop behind it is
  visible, meaning the monitor's active workspace has no tiled or fullscreen
  window, no special workspace (the Spotify space, the scratchpad) is open over
  it, and the widgets board is closed. Otherwise time is frozen and the
  shader renders only when an input changes (workspace pan, mood colors, the
  minute, the dusk transition, the album-art crossfade). The special workspace
  is read from the monitor's `specialWorkspace`, refreshed on Hyprland's
  `activespecial` event. It also freezes once the user has been idle for the
  shortest hypridle timeout (`Sys.idleTimeout`, 150 s, when the screen dims),
  read from an `IdleMonitor` in `Perf.qml` that respects idle inhibitors. That
  covers the idle lock and DPMS off, where frames are never shown but the
  clock used to keep ticking.
- **Wallpaper overlays:** on the planet the status-line dot pulses from the shader
  clock (`scene.time`), so it adds no frames of its own; on the motherboard it stays
  still, so the board can stop redrawing. It sits outside the clock
  block's shadow layer: a change inside a `layer.enabled` item costs Qt a second
  frame, so a layered item that changed every tick would double the wallpaper's
  frame rate. For the same reason the planet shader is never a live layer: it
  reaches its layers only through sparse `scheduleUpdate()` keyframes (below).
- **Pusheen pet:** the cat is one pre-cropped PNG plus a drawn spark, with no
  layers or effects. Its breathing and quote timers run only while the wallpaper
  is live, so a frozen wallpaper stays completely still; in eco mode the cycle
  and chatter intervals lengthen.
- **Lock screen sky:** a separate process with its own copy of the textures
  (freed on unlock). It animates at the same frame rates and eco rules while
  someone is at the lock: after 30 s with no key press or pointer motion the
  sky freezes and renders nothing until the next input, and the unlock flare
  always animates. Its only loop is the glint while a password is checked,
  capped at six passes.
- **Agent critters:** their looping motion is computed from the shader clock
  (`scene.time`), so they add no frames of their own: they move at the scene's
  frame rate and freeze with it. On the motherboard, a done or ready critter that is
  not dancing, swaying to music, walking, hovered, whipped or cheering steps its clock
  in 0.2 s increments, so a board with only idle sessions redraws at 5 fps instead of
  the board clock's 15. Only arrivals, the hop on a status
  change, walking to a new spot, a helper hopping out or back, the whip on click, the
  pet heart and the finish cheer use short vsync animations. The sprite has no layer, so
  animating it does not re-render an offscreen texture. Shadows bake their fixed gradient into a 64×64 texture (16 KiB each);
  hops, sway and sunlight animate its transform and opacity without repainting
  the gradient. Hidden helpers stop reading the clock. Gear
  that loops (notes, spout, antenna wobble) exists or reads the clock only on critters
  that wear it and only in the states that show it. The bubble's shadow layer exists
  only while the bubble is visible.
- **Motherboard scene is baked:** `board.frag` renders the static board once into a
  `ShaderEffectSource` with `live: false`, sized to the screen plus the full workspace pan
  range. It renders again only when the size or the mood colors change, 400 ms after the
  last change. Per frame the scene costs one textured quad plus cheap overlays:
  - the pan only moves the baked texture;
  - the five fans are one `fans.frag` quad whose per-fan angles, blur and arc
    uniforms change once per board frame; while the fans stand still the quad is a
    `layer.enabled` item, so it renders again only when its glow or colors change
    and otherwise costs one texture copy;
  - LEDs, Q-code segments, glow bands and the GPU strip are plain rectangles;
  - the DIMM light bars are one `dimms.frag` quad over the four bars;
  - the IO shroud display is plain text that changes only with the agenda file or the minute;
  The board clock runs at 15 fps on AC and 12 fps in eco, with its own `Ticker`
  frame count. Nothing on the board uses a `Behavior` or another vsync animation for
  telemetry: any running animation re-renders the whole wallpaper at the display
  rate, and the old LED, DIMM, Q-code and `Odometer` fades kept the scene at 60 fps.
  Values ease per board frame instead and snap once they are within a small step of
  the target, so they stop changing when the reading is steady. Readout glyphs
  crossfade on the board clock; a cell reads the clock only while it fades.
  Telemetry (`Telemetry.qml`) reads `/proc` and sysfs in-process every 60 s (120 s
  in eco) while the scene is shown. Each time the scene starts or comes back into view
  it takes two readings 2 s apart, so CPU load has a fresh delta at once, and then
  settles to the slow interval; CPU, GPU, disk and network rates are averages over
  that interval. The die is cached in one texture at the output pixel density. Core load meters
  use `die-core.frag` with antialiased borders; the floorplan, labels, core loads
  and iGPU tint redraw only when telemetry or appearance changes. Core loads
  are normalized once per reading instead of allocating and easing an array on
  every board tick. AMD cache domains use up to four columns with additional
  rows, so eight cores stay readable instead of becoming eight narrow strips.
  Unknown Radeon models omit speculative CU counts, and the AMD memory interface
  uses a generic label rather than claiming LPDDR5X. Cache labels fit their
  band height on multi-domain chips. In an isolated GPU-backed Qt preview of
  the G14 topology at 264×200, with another item moving at 15 fps, the settled
  die went from 207 alpha nodes in 19 batches to one cached node in one batch.
  This measures scene submission, not whole-desktop GPU time or battery life. `hw-probe` runs once at load to find
  the hwmon, GPU, NVMe and battery paths, the CPU topology and the board strings.
  Measured headless at 1920x1200 on the t14: 2.0% of one core at 15 fps with the 60 s
  interval, against 3.4% at 17 fps with the old 2 s interval.
  The board has no looping motion of its own: no bus pulses, the DIMM bars light
  without a chasing segment, and the status dot stays still. The clock keeps
  ticking, but a tick that changes nothing draws no frame, so with the fans still,
  no critters and no music the board renders only when a reading lands or the
  minute changes. Measured headless the same way, it then drew no frames at all
  between readings and used 0.2 to 0.4% of one core, against about 30 ms of GPU time
  per second and 3% of one core at a steady 15 fps before. Critters, spinning fans,
  music and glyph fades bring the board clock's frame rate back while they move.
  Even a hidden `ShaderEffect` whose uniform follows the clock requests a frame
  every tick, so remove clock-driven effects instead of hiding them.
- **Planet scene is keyframed:** while its inputs hold still, `horizon.frag` renders
  only into two `ShaderEffectSource` keyframes (`live: false`, `scheduleUpdate()`),
  one every 8 ticks on AC (0.27 s) and every 5 in eco (0.5 s), each one ahead of the
  clock. Every frame `crossfade.frag` blends the last two, so cloud drift, planet spin,
  twinkle, aurora and the music swell still move smoothly while the full shader runs
  about 4 times a second instead of 30. Rendered offline at 1920x1200 and 3840x2160,
  a 0.27 s crossfade stays within 1/255 of the true frame on 99.9% of pixels; the rest
  are single twinkling star pixels. Any other input (workspace pan, sun path, sky
  change, mood colors, cover fade, spin, wish, detail, the minute) switches back to
  drawing the shader directly at the tick rate with the keyframes hidden, and
  keyframing resumes 300 ms after the last change. Meteors and the satellite move too
  fast to crossfade: `transit.frag` draws each one in a small rectangle around its
  path, only while it is on screen, masked by the planet and moon and tone-mapped like
  the sky. Each `scheduleUpdate()` costs Qt one extra window frame, so keyframes stay
  sparse. Measured headless at 1920x1200 on the t14 with `INTEL_MEASURE`: GPU time per
  second fell from about 200 ms to 72 ms on AC and from 58 ms to 37 ms in eco, for
  about 0.5% more of one CPU core on AC.
- **Planet shader skips invisible work:** texture taps and noise whose result is
  multiplied by zero are not computed: city lights only where the night veil is
  nonzero, cloud shadows and terrain relief only on the day side (relief only on land),
  cloud and land grain only where the globe is magnified, and the aurora only at night.
  The output is pixel-identical; on the Iris Xe at 1920x1200 a full-effects daytime frame
  costs about 3.5 ms instead of 4.4 ms.
- **Sky touch:** one `MouseArea` under the critters hit-tests the sun, moon and planet
  with arithmetic on pointer moves and switches the cursor only when the target
  changes. The sky change, the wish streak and the spin fling are vsync animations that
  run only while they play.
- **Workspace pan:** the planet slides as a rigid globe with a slight spin in
  the direction of travel; the moon, galaxy and stars follow in the same
  direction with less parallax, so depth reads consistently.
- **Frame rates:**
  - Planet: 30 fps with all effects on AC. Motherboard: a 15 fps clock on AC and 12 fps
    in eco, drawing a frame only on ticks that change something.
  - The scene clock (`Ticker.qml`) counts whole 60 Hz refreshes (`Perf.frames`): 2 on AC
    and 6 in eco for the planet, 4 and 5 for the board. Each tick is scheduled on a
    fixed grid of that period, not as a repeating interval, and the scene time advances by
    exactly one period, so every frame stays on screen for the same number of refreshes.
    A period that is not a whole number of refreshes judders: the old 125 ms board tick
    was 7.5 refreshes, so frames alternated between 117 and 133 ms.
  - In eco mode (on battery, power-saver profile, or forced): 10 fps for the planet, and
    meteors, satellite and its trace, high-altitude airglow, aurora and the sunglint
    wind patches turn off.
  - Transitions always run at full vsync while they are happening.
- **Render mode control:** the bar chip, or
  `quickshell -c shell ipc call perf set auto|eco|full`. The setting is not
  persisted and resets to `auto` when Quickshell restarts.
- **Bar polling:**
  - Stats read `/proc` in-process, with no subprocesses. The tunnel list comes
    from the same `/proc/net/dev` read as the network speed.
  - GPU load comes from the counter `bar-probe` finds once at startup:
    `gpu_busy_percent` on AMD, or RC6 idle residency on Intel. On Intel, busy is
    the share of the poll interval not spent idle, scaled by the requested clock over
    the maximum clock (`rps_cur_freq_mhz` / `rps_RP0_freq_mhz`, read at each poll):
    the t14's Iris Xe stays awake at its 300 MHz efficient clock through 25 to 55% of
    an idle desktop, which the unscaled share showed as that much load. `hw-probe`
    reports the same pair, so the motherboard's GPU readout, iGPU tint and fans agree
    with the bar. The chip hides when neither exists.
  - `bar-probe` also reads the keyboard layout from `hyprctl`. When Quickshell
    starts before Hyprland's socket answers, that line is empty, so the bar reruns
    the probe up to five times, 2 s apart, until it gets a layout.
  - CPU, GPU, memory, load average and temperature are read every 60 s, after two
    readings 2 s apart whenever polling starts. Network speed and the tunnel list
    are read every 5 s, so the VPN chip still reacts quickly.
  - Polling stops while the bar is hidden or a window is fullscreen, and runs
    at half rate in eco.
  - CPU and GPU are averages over the 60 s interval. The bar only shows a new value
    once it moves by at least 5 points (2 for memory) or 3 °C (`panel.settle`), so
    idle jitter does not keep the digits changing.
  - Notifications arrive through a single `swaync-client -swb` stream.
  - AirPods status comes from `airpods-status`, a user service that runs only while
    the `airpods-tui` daemon runs (`Upholds=` on the daemon, `BindsTo=` on the
    status service). It writes each `airpods-tui --waybar-watch` line to
    `$XDG_RUNTIME_DIR/airpods/status.json`, and the bar watches that file, so the
    bar spawns no process and polls nothing. The file is removed when the service
    stops, which hides the chip.
  - Visible bars share one `defguard-client status --json` query. The network
    sample triggers it when the interface list changes, or once a minute while
    the list is stable. A failed query shows status unavailable and retries
    after 10 s on the next sample.
  - The work laptop's `work-net-status` user service checks NetBird every 10 s,
    publishes changes to `$XDG_RUNTIME_DIR/work-net/status.json`, and sends a
    notification when NetBird needs login.
- **The OSD** exists only while it is visible.
- **Hyprland:** `borderangle` animates `once` per focus change. Never use
  `loop`: it forces a compositor redraw every frame forever.
- **Rule for new chrome:** no `Animation.Infinite`, no `Timer` that runs while
  nothing is visible, no `FrameAnimation` without an off switch tied to
  visibility and `Perf.eco`, and nothing that changes every frame or tick inside a
  `layer.enabled` item.

## Reliability

- Ghostty opens the Zellij session `main`. The first window creates it, and
  additional windows attach to the same session. After a crash or reboot,
  opening Ghostty restores the saved panes and runs their commands automatically.
  Set the Home Manager option `custom.zellij.ghosttySession` to another session
  name or to `null` for the welcome picker. Super+Enter opens the configured
  session. Super+Shift+Enter opens the picker in a new Ghostty window.
- Ghostty advertises `xterm-ghostty` to local programs. Zellij sets
  `xterm-256color` inside its panes. The terminal launchers preserve full
  session names when pruning deliberately closed sessions.
- Resurrecting an interactive Neovim pane opens its saved files, tabs and
  splits. Each pane has its own checkpoint under Neovim’s state directory.
  Interactive Codex panes use the session ID recorded by the Codex
  `SessionStart` hook. Review and trust `codex-zellij-session` when Codex
  prompts on first use. If that ID is unavailable, Codex opens its resume picker
  or uses the session explicitly named at launch.
- GNOME Keyring is the desktop Secret Service on `g14` and `t14`, enabled by
  the NixOS desktop profile. Its module supplies the daemon, GCR 3 unlock
  prompt, D-Bus activation and memory-locking wrapper. GCR 4 remains available
  for other desktop consumers; the separate GCR SSH agent is disabled because
  OpenSSH owns the SSH agent. Seahorse uses `programs.seahorse.enable` for
  system and D-Bus integration and appears as **Passwords and Keys (Seahorse)**
  in the app launcher. Its launcher retains the upstream MIME handlers and
  activation settings.
- Initial login through greetd or a console requires the account password:
  fingerprint authentication is disabled in the shared `login` PAM stack that
  greetd includes. This lets login unlock the `login` keyring when its password
  matches the account password. Fingerprint unlock remains available in
  Quickshell and the Hyprlock fallback. `passwd` has GNOME Keyring integration,
  with the Unix password rule set to `required` so success continues to the
  keyring update instead of returning early. This synchronizes an ordinary user
  password change when
  the old password also unlocks the login keyring; root resets and declarative
  password replacements cannot supply the old password. A deliberately separate
  keyring password is managed through Seahorse.
- Fingerprint authentication supplies no password to decrypt a locked keyring.
  The Quickshell lock uses its own password/fingerprint PAM files and does not
  unlock the keyring; the Hyprlock fallback has GNOME Keyring PAM integration.
  Screen locking does not explicitly lock the keyring. Use Seahorse's **Lock**
  action when needed; applications that need secrets may prompt afterward.
  The YubiKey helpers remember OATH access through ykman's encrypted cache and
  the OS keyring, so changing the keyring password does not disable remembering.
- The wallpaper, bar, OSD, sidebar and board all run in one Quickshell process,
  so a QML error takes down the whole desktop shell. The systemd user service
  restarts it every 2s, which turns an error into a restart loop, not a fix.
- `WlSessionLock.locked = false` is fire-and-forget: a locker that quits without
  the compositor's confirmation leaves the session locked on a black screen with
  no client to type into (seen 2026-10-18 on Hyprland 0.56.2 — fingerprint auth
  succeeded, the lock sent the unlock and quit, and the session stayed locked for
  three and a half minutes until whatever late event released it). The lock
  therefore waits for `secure` to drop before exiting, and an unlock still
  unconfirmed after 5 s exits 3 so the wrapper's hyprlock fallback takes over
  interactively. To check whether a session actually unlocked, watch hypridle's
  log for `Wayland session got unlocked` — a PAM `Authenticated successfully`
  line only means the password matched.
- The config build (`mkConfig` in `quickshell/default.nix`) runs
  `qmllint` with explicit `import` and `syntax` errors, using absolute paths
  so Qt 6.12 matches local singletons to the generated `qmldir`. Other lint
  categories are disabled without parsing the tool's help text. A missing or unknown QML
  type therefore fails `nixos-rebuild`, instead of shipping a shell that
  crash-loops.
- New files under `quickshell/` must be `git add`ed before rebuilding. The
  flake only sees tracked files, so an untracked `Foo.qml` is silently missing
  from the build. The lint catches a reference to it, but not a file that
  nothing references.
- The root `shell.qml` sets `//@ pragma UseQApplication`; without it tray
  menus cannot open.
- Never run `airpods-tui --waybar` or `--waybar-watch` from the bar. Without a
  reachable daemon they open their own Bluetooth connection, which fights the
  daemon's. `airpods-status` waits until the daemon socket accepts a connection
  before it starts the watch.
- AirPods IPC clients cannot hold the daemon's state lock while sending a
  snapshot. Outgoing queues are bounded; stalled writes time out after five
  seconds, and a client that misses events is disconnected. The TUI exits when
  its event stream closes; reopen it for a fresh snapshot. The daemon's
  `Upholds=` restarts the status watcher while the daemon remains active.
- The local `clip-image` helper checks for one input file, a regular file type
  and a PNG signature before contacting Wayland. It offers PNG bytes and file
  references together; filename bytes are percent-encoded in the file URI.
  This checks the signature, not the complete PNG structure.
- The helper services behind the bar and lock (`airpods-tui`, `airpods-status`,
  `lyricsd`, `moodd`, the `agenda-*` units, `work-net-status`, `cliphist`
  and `wl-clip-persist`) run sandboxed from the baseline in
  `home/modules/systemd/lib.nix`: read-only system, an empty home and runtime
  directory, and only the address families they need. Each unit lists the
  sockets and paths it may see (`BindReadOnlyPaths=`, `BindPaths=`,
  `RuntimeDirectory=`, `CacheDirectory=`); a new file a helper reads or writes
  must be added there, or the access fails inside the sandbox. The
  `airpods-tui` daemon runs with `XDG_RUNTIME_DIR` set to
  `$XDG_RUNTIME_DIR/airpods-tui`, so its socket lives there, and
  `$XDG_RUNTIME_DIR/airpods-tui.sock` is a symlink to it for the interactive TUI.
- None of those helpers sees the real session bus. Each D-Bus client gets a
  `dbus-proxy-<name>.service` (`custom.sessionBusProxy` in
  `home/modules/systemd/dbus-proxy.nix`) that passes only the names and methods
  it needs: MPRIS property reads and change signals for `lyricsd` and `moodd`,
  those plus play and pause for `airpods-tui`, notifications for the agenda units
  and `work-net-status`, and only `StartUnit` for `agenda-mcp`. A helper that
  starts calling a new D-Bus method fails with `Access denied` until its proxy
  rules list it.
- `activelayout` handlers (OSD, bar chip, lock) ignore keyboards named
  `hl-virtual-keyboard-*`. `wtype` (clipboard paste, `yubikey-totp`) creates one
  per run, and Hyprland reports its layout as `none` or `error`, which would
  flash the OSD and break the bar chip.
- Both root `shell.qml` files (desktop and lock) set
  `//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray` for grayscale text
  antialiasing.
- Hyprland runs a Lua config, so `hyprctl keyword` is refused and
  `hyprctl dispatch` (and Quickshell's `Hyprland.dispatch`) takes a Lua
  dispatcher such as `hl.dsp.focus({ workspace = "m+1" })`, not the old
  `workspace m+1` form. Change settings and rules at runtime with
  `hyprctl eval`. `hl.monitor` merges into the existing rule for that output,
  so `hypr-monitor on` always sets `disabled` and `mirror` as well.
- Check a Hyprland config change before switching:
  `Hyprland --verify-config -c hyprland.lua` parses it without starting the
  compositor. Plugin settings show as unknown keys there, because plugins load
  only in a running session.
- To debug a live failure: `quickshell list --all`, then
  `quickshell log /run/user/$UID/quickshell/by-id/<id>/log.qslog`.

## Control surface

| Action | Command |
| --- | --- |
| Toggle the bar | Super+Shift+B, `quickshell -c shell ipc call bar toggle` |
| Focus mode (no gaps, no bar) | Super+Shift+G or the sidebar Focus toggle; both share the same runtime state |
| Sidebar / widgets board | Super+D, `ipc call sidebar toggle`, `ipc call widgets toggle` |
| Sidebar agents page | Super+C toggles the desktop sidebar on its agents page |
| Zellij inbox | In Zellij, press `Ctrl+Space` then `a` to toggle the built-in inbox for Claude, Codex and other pane activity. When the inbox is empty, Zellij shows its Sessions tab. |
| Spotify space | Super+O: toggles `special:spotify`, launching Spotify and moving it there if needed (`spotify-space`). Spotify windows always open there. Switching workspace on that monitor (keys, scroll, swipe) dismisses it (`spotify-space watch`, started by `exec-once`) |
| Generic scratchpad | Super+S toggle, Super+Shift+S move window there |
| Agent session | Click its critter on the wallpaper (the whip lands on it) or pick it on the sidebar agents page; either way `wall-agents open SESSION PANE` runs: focuses the window showing that zellij session (its title starts with `SESSION \|` once Ghostty's `🔔 ` bell and `🔍 ` zoom prefixes are dropped), switching to its workspace on whichever monitor holds it, then that tab and pane. Hyprland refuses window focus while the closing sidebar still holds exclusive keyboard focus, so the script repeats `focuswindow` every 50 ms (up to 1 s) until that window is active. With no such window it opens Ghostty on `zellij attach SESSION` and focuses the pane once the client attaches |
| OSD | `ipc call osd volume`, `ipc call osd mic`, `ipc call osd brightness <0-100>` |
| Render mode | `ipc call perf cycle`, `ipc call perf set eco`, `ipc call perf status` |
| Floating lyrics | Super+Y, `ipc call lyrics toggle`, the "Sky lyrics" sidebar toggle. Persisted |
| Album art in the sky | `ipc call art toggle`, the "Cover sky" sidebar toggle. Persisted, on by default |
| Sky | Click the wallpaper (no keybinding). Click the sun to watch it set: the sky eases to dusk (18:24) and the sun glides down until it sits on the limb; click it again to return to the real time. Click the moon for night (23:12) during the day, or for a sunrise into midday (13:00) when the real sun is below 30%; click it again to return. Changing to a mode always runs forward in time (so night from day passes through the sunset, and day from night through the dawn), returning runs the same path backward, and the transition takes 5 s plus about half a second per sky hour (at most 12 s) on a slow-start, long-settle curve, so most of it is spent in the golden part. The planet does not move while the sky changes. Click empty sky to make a wish: a shooting star leaves the click point, heading away from the planet. Drag the planet to spin it (it keeps spinning a little after a quick release), or click it for a small nudge. The cursor shows a hand over the sun and moon and an open hand over the planet. `ipc call sky toggle\|dusk\|night\|day\|now\|status` does the same from scripts. Not persisted |

The `volume` and `brightness` scripts in `home/modules/scripts` call the OSD, and
fall back to `notify-send` when Quickshell is not running.

The widgets board leads with a scrollable **Open todos** card containing the
essential vault tasks: unchecked Markdown tasks under `daily notes/` plus tasks
with a 📅 due or 🛫 scheduled date anywhere else, matching the `Home.md` task
queries (templates, hidden folders, fenced code and empty checkboxes excluded).
Overdue tasks come first, followed by today's tasks, undated tasks,
and future tasks. Each row shows its date and source note; clicking opens the
note in Obsidian. The board scrolls on shorter screens. The bar keeps the open
todo count ahead of the next event and highlights the agenda while todos remain.
During 09:00–22:00, the minute reminder service also sends a persistent todo
review once per three-hour slot (09:00, 12:00, 15:00, 18:00, 21:00), rotating five
tasks at a time so the backlog gets seen. Completed tasks disappear on the next
three-minute agenda refresh.

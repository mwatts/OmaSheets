# Blood UI Guidelines for iOS and iPhone Duo
This guide defines defaults, layout rules, host-bridge practices, and verification steps for Blood `pkg/ui` apps on iOS and **iPhone Duo**. Every rule reflects behavior verified in Blood `0.0.23` (`pkg/ui/ios/`, `pkg/ui/mac/metal_mac.m`) and Xcode `27.3` (`iOS 27.3` simulator runtime `24C64`, `DeviceHub.app`).

## 1. Hardware Geometry and Runtime Defaults
iOS devices and **iPhone Duo** (`iPhone19,4`, product class `V68`) expose different screen geometries, corner radii, and safe areas across postures.
| Target / Display | Logical Size (`@3x`) | Pixel Size | Corner Radii (`UL / UR / LL / LR`) | Notes |
|---|---:|---:|---:|---|
| iPhone Duo Cover (`--display=1`, `primary`) | `466 × 678 pt` | `1398 × 2034` | `8 / 59 / 8 / 59 pt` | Asymmetric corners (`8 pt` hinge side, `59 pt` outer side); right clock/status rail leaves ~`385 pt` usable width |
| iPhone Duo Inner (`--display=3`, `primary-1`) | `669 × 951 pt` (`951 × 669 pt` landscape) | `2007 × 2853` | `55 / 55 / 55 / 55 pt` | Symmetric `55 pt` corners; landscape status/clock rail sits on the right edge (`safeAreaInsets.top == 0`, `left == 0`) |
| iPhone Duo Resizable (`--display=5`) | Dynamic | Up to `7680 × 4320` | `0 / 0 / 0 / 0 pt` | Requires `UIApplicationSceneManifest` + `UILaunchScreen` |
| Standard iPhone Portrait (e.g. `18 Pro Max`) | `440 × 956 pt` | `1320 × 2868` | `~55 pt` | Top Dynamic Island (`safeAreaInsets.top ~ 59 pt`) and bottom home indicator (`~34 pt`) |
| iOS Simulator Defaults (`iOS 27.3`) | — | — | — | `appearance = light`, `content_size = large`, `increase_contrast = disabled`; iPhone Duo requires **`iOS 27.1+`** runtime |

## 2. Safe Area and Hardware Corner-Radius Rules
Do not rely on `UIView.safeAreaLayoutGuide` alone on iPhone Duo. When the system moves the status bar to the right edge in landscape, `safeAreaInsets.top`, `safeAreaInsets.left`, and `safeAreaInsets.bottom` report `0 pt`, even though the hardware bezel clips a `55 pt` circular arc out of all four corners.
- **Calculate corner clearance against `R = 55 pt`.** At `y = 4 pt`, a `55 pt` corner curve clips `34.4 pt` inward from the left edge. At `(x = 22 pt, y = 18 pt)`, the point lies `49.6 pt` from the corner center `(55, 55)`, clearing the `55 pt` bezel with `5.4 pt` to spare.
- **Apply minimum corner-safe insets in the UIKit host.** Pin the `BloodSurface` view to `self.view` using `topAnchor`, `leftAnchor`, `rightAnchor`, and `keyboardLayoutGuide.topAnchor` (avoid `leadingAnchor`/`trailingAnchor` when reading `safeAreaInsets.left`/`right` so RTL locales stay aligned):
  - `top = max(safe.top, 18.0)`
  - `left = max(safe.left, 22.0)`
  - `right = max(safe.right, 22.0)`
  - `bottom` extra offset above `keyboardLayoutGuide.topAnchor` = `safe.bottom < 18.0 ? (18.0 - safe.bottom) : 0.0`
- **Recompute insets on every transition.** Call `updateCornerSafeInsets` from `viewDidLoad`, `viewSafeAreaInsetsDidChange`, and `viewDidLayoutSubviews` so folding, unfolding, and rotation update immediately.
- **Extend the opaque root fill behind the bezel.** Set `self.view.backgroundColor` to the app's root canvas color (for example `#111318`). Keep the first Blood root quad opaque and full-viewport so `BloodViewController`'s linear-sRGB superview tinting matches seamlessly under the rounded bezel.

## 3. Responsive Breakpoints and Touch Ergonomics
Read `v.width()` in `draw` when layout structure changes by width. `v.width()` marks the frame viewport-dependent so folding, unfolding, or rotating triggers an automatic rebuild.
- **Use three width tiers:**
  - **Compact (`vp_w < 600 pt`):** Folded iPhone Duo cover (`~385 pt` usable) and portrait iPhone (`~440 pt`). Shorten header copy (`OMA`, `Cmds`, `?`), split dense toolbars into two rows, collapse secondary presets into overlays, and size modal sheets to `vp_w - 24 pt` with `12 pt` horizontal margin.
  - **Medium (`600 <= vp_w < 960 pt`):** Unfolded iPhone Duo (`669–951 pt`) and portrait iPad. Use a full header without desktop shortcut suffixes, a two-row toolbar so every action stays visible without clipping, and `500–540 pt` modals.
  - **Desktop (`vp_w >= 960 pt`):** Full single-row toolbar, keyboard shortcut hints (`Cmd+Space`, `F1`), and wide modals.
- **Size touch controls above desktop minimums.** Desktop `18–22 pt` buttons are too small for touch. On compact and medium widths, use at least `28–30 pt` heights for dense productivity bars (`36–38 pt` bar height), `24×24 pt` or larger color swatches with `pad: ui.Insets.all(0.0)`, and `>= 44×44 pt` for standalone primary actions.
- **Avoid double borders on nested headers.** When a container (`row` or `col`) draws a border, give inner `text_box` labels a borderless text style. Passing the bordered style to both parent and child draws double lines and shifts text baselines relative to sibling cells.
- **Avoid hairline Unicode symbols.** Thin Unicode glyphs (`↶`, `↷`) lose legibility at small sizes on mobile displays. Use plain short labels (`Undo`, `Redo`) or native SF Symbols (`v.icon`, backed by `UIImage systemImageNamed:` on iOS).
- **Use Blood `0.0.23` `ui.Style` and accessibility primitives:**
  - Set `corners: .Squircle` and `text_trim: .Cap` on buttons, tabs, badges, and modal cards for Apple-native corner geometry and optical vertical centering.
  - Set `pressed_bg`, `hover_border`, `pressed_border`, and `hover_color` for zero-rebuild paint-only interactive feedback.
  - Call `v.describe_heading()` after header and modal title `text_box` calls so VoiceOver announces headings accurately.
  - Set `overscroll: .Stretch` on `v.scroll` containers for native iOS edge-stretch feedback.
- **Clip scrolling header strips explicitly.** Set `clip_children: true` on header rows as well as the grid body so partially visible columns clip cleanly at the viewport edge.

## 4. Touch Panning, Viewport Sizing, and Keyboard Input
Blood `0.0.23` `pkg/ui/ios/BloodViewController.m` and `pkg/ui/ios/surface.blood` add single-line editor text and selection mirroring (`push_editor`, `blood_ui_set_ime_cursor`, `ui.ios.EV_SELECT = 256`), deferred keyboard show/hide (`syncKeyboard:`), deferred touch focus (`hold_touch_focus`), and `REQ_DRAGGING` (`16u32`) so `on_drag` controls (such as column/row resize handles) do not collide with pan scrolling. Upstream `BloodViewController.m` still sends vertical-only touch drags (`a: 0, b: dy`) with `mods: 0`, sentence autocapitalization, and only three hardware keys (`Escape`, `Tab`, `Enter`). Productivity apps on iOS and iPhone Duo should keep all `0.0.23` editor/drag features and add four host upgrades:
- **Forward 2D precise touch panning.** In `track:`, send both horizontal and vertical deltas with `UI_WHEEL_PRECISE`:
  ```objc
  [self send:Scroll mods:UI_WHEEL_PRECISE a:fixed(p.x - _previous.x) b:fixed(p.y - _previous.y) text:nil];
  ```
  Blood decodes `a` and `b` with negated sign (`dx = -a / 16.0`, `dy = -b / 16.0`), matching natural iOS touch scrolling (dragging left reveals columns to the right; dragging up reveals rows below). Setting `UI_WHEEL_PRECISE` lets the Blood handler scale deltas in points (`24 pt/row`, `72 pt/col`) instead of discrete mouse clicks.
- **Sync viewport fit on `EV_RESIZE`.** In `blood_ios_event`, compute visible row and column counts from `(a / 16, b / 16)` and update session fit bounds. Do not clamp horizontal scroll origin to `cols - DESKTOP_VISIBLE_COLUMNS`, or narrow screens cannot scroll past column `A` on sheets with fewer than `12` columns.
- **Disable smart text mutations on formula and code inputs.** On the hidden `UITextField` (`_input`), set:
  - `autocorrectionType = UITextAutocorrectionTypeNo`
  - `spellCheckingType = UITextSpellCheckingTypeNo`
  - `smartQuotesType = UITextSmartQuotesTypeNo`
  - `smartDashesType = UITextSmartDashesTypeNo`
  - `smartInsertDeleteType = UITextSmartInsertDeleteTypeNo`
  - `autocapitalizationType = UITextAutocapitalizationTypeNone`
  Smart quotes silently turn `=IF(A1>0,"Yes","No")` into curly quotes and break formula parsing.
- **Forward hardware keyboard navigation keys.** In `pressesBegan:`, map arrow keys (`Up`, `Down`, `Left`, `Right`), `DeleteOrBackspace`, `DeleteForward`, `Escape`, `Tab`, and `ReturnOrEnter` along with `Cmd`/`Shift`/`Alt`/`Ctrl` modifier bits (`1`/`2`/`4`/`8`).
- **Rely on `pkg/ui` for double-tap detection.** `pkg/ui` (`step.blood`) computes `clicks` from `(x, y, now_ns)` inside `Scene`, so passing monotonic nanoseconds from `CACurrentMediaTime() * 1e9` enables double-tap automatically without extra UIKit gesture recognizers.

## 5. System Appearance, Status Bar, and Scene Manifest Defaults
Because iOS simulators and most user devices default to **Light Mode** (`appearance = light`), dark Blood apps must align system chrome explicitly:
- **Match status bar and UIKit style to the Blood theme.** In the root `UIViewController`:
  - Return `UIStatusBarStyleLightContent` from `preferredStatusBarStyle` for dark themes (or `UIStatusBarStyleDarkContent` for light themes) so status bar text never vanishes against the canvas.
  - Set `self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark` (or `.Light`) so the software keyboard, edit menus, and alert sheets match the Blood canvas.
- **Use `UISceneDelegate` and `UILaunchScreen` in `Info.plist`.**
  - Include `UIApplicationSceneManifest` with `UISceneDelegateClassName` so iOS delivers full resizable and foldable scene transitions (`iPhone Duo` fold/unfold and iPadOS Stage Manager).
  - Include `<key>UILaunchScreen</key><dict/>` so iOS renders at native resolution instead of letterboxed compatibility mode.
  - Set `UIDeviceFamily` to `[1, 2]` (iPhone + iPad) and declare all supported orientations (`Portrait`, `LandscapeLeft`, `LandscapeRight`, plus `PortraitUpsideDown` on iPad).

## 6. Blood `pkg/ui` iOS Capability Matrix
Only a subset of desktop `ui.WindowHost` and Metal features exist in the iOS host today. Design Blood iOS apps around what is wired:
| Capability | Status on iOS (`pkg/ui/ios` + `metal_mac.m`) | Guidance |
|---|---|---|
| Core Metal rendering (`quads`, `tris`, `strokes`, `clips`, `TextRun`) | Supported | Full `@3x` Retina Metal pipeline shared with macOS |
| `WindowHost` ABI symbols (`7` of `59`) | Supported (`measure_text`, `font_metrics`, `present_frame`, `a11y_update`, `a11y_announce`, `set_ime_cursor`, `toggle_fullscreen` no-op) | Keep iOS entrypoints on `ui.ios.Surface` so unused desktop symbols do not link |
| SF Symbols (`UI_ICON_SYMBOL`) and Emoji (`UI_ICON_EMOJI`) | Supported | Rasterized via `UIImage systemImageNamed:` with optical centering |
| File icons (`UI_ICON_FILE`, `UI_ICON_PREWARM`) | Skipped (`#if TARGET_OS_IOS`) | Use SF Symbols instead |
| `ImageInst` (`v.image`) uploads | Unavailable (logs warning) | Avoid `v.image` or add Metal texture upload support in the UIKit host |
| `frost` translucent glass style | macOS only | Use solid or alpha-blended `ui.Style.bg` colors on iOS |
| `WindowHost` clipboard and haptics | Not wired in `BloodViewController.m` | Add `UIPasteboard` / `UIImpactFeedbackGenerator` bridges if needed |
| Persistence via `initWithSnapshotURL:` | Supported | Pass a writable `Documents/` URL if `Surface.requests(..., dirty: true)` is used; return `dirty: false` for bundled read-only seed files |
| FFI handle storage | Supported (`std.hot`) | Store `IosSession { surface, app }` in `std.hot.try_box_new` and borrow via `std.hot.try_with_box_mut` inside `@export("blood_ios_*")` |

## 7. Build, DeviceHub, and Simulator Workflow
Build the Blood static library and link the UIKit + Metal `.app` bundle with:
```sh
blood build omasheets_ui_ios \
  --emit staticlib \
  --target ios-sim-arm64 \
  --emit-header target/blood/ios/BloodApp.h \
  -o target/blood/ios/libomasheets_ios.a
```
Link `main.m`, your `UIViewController` host (`OmaSheetsViewController.m`), Blood's locked `pkg/ui/mac/metal_mac.m` from `$HOME/.cache/blood/v1/pkgs/<blake3-hash>` (resolved via `package.lock`), and `libomasheets_ios.a` with `xcrun --sdk iphonesimulator clang -std=c23 -fobjc-arc -target arm64-apple-ios17.4-simulator`, then ad-hoc sign with `codesign --force --sign -`. See `packages/ui_ios/build_ios_sim.sh` for the complete script.

### Xcode `27.3` `DeviceHub.app` Operational Notes
- **Start simulators through `DeviceHub`, not headless `simctl boot`.** Running `xcrun simctl boot` before `DeviceHub` connects leaves `FramebufferProviderStates: ["none"]` and triggers `DeviceKitError 4002` ("Live device view took longer than expected to connect"). Use `Device -> Start` in `DeviceHub`, then run `xcrun simctl install` and `xcrun simctl launch`.
- **Restart `DeviceHub` after installing a new runtime.** After `xcodebuild -downloadPlatform iOS`, quit and reopen `DeviceHub.app` so it reconnects to the active `CoreSimulatorService` instance.
- **Specify `--display` when capturing iPhone Duo screenshots.** iPhone Duo exposes multiple displays, so `xcrun simctl io <UDID> screenshot` fails unless you pass `--display=1` (cover) or `--display=3` (inner unfolded).

## 8. Pre-Ship Verification Checklist
- [ ] `blood check`, `blood test`, and `blood lint` pass with `0` findings across UI and iOS bridge packages.
- [ ] Tested on **iPhone Duo folded (`--display=1`)**: no text truncation in top bar, no clipped toolbar buttons, no overlap with the right clock/status rail, and clear top-left/bottom-left corners.
- [ ] Tested on **iPhone Duo unfolded (`--display=3`)** in both portrait and landscape: `55 pt` bezel corners clear all top/bottom chrome, and live fold/unfold resize updates layout without restarting the app.
- [ ] Tested on **standard portrait iPhone** under **Light Mode**: status bar remains legible (`UIStatusBarStyleLightContent`), software keyboard matches theme, and keyboard does not cover active input.
- [ ] Verified 2D touch panning scrolls both rows and columns smoothly, and typing quotes/formulas does not inject curly smart quotes.
- [ ] Verified modal overlays (`Commands`, `Help`, `Find`, `Go To`) fit inside folded width (`< 385 pt`) with reachable close controls.

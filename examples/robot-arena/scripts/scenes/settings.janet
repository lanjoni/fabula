(import fx :as fx)
(import ui :as ui)
(import fbl/draw :as fbl.draw)
(import fbl/input :as fbl.input)
(import fbl/render :as fbl.render)

(def- ink-color [232 244 246])
(def- panel-bg [12 20 28 220])
(def- panel-border [72 102 121])
(def- title-color [147 241 183])
(def- hint-color [150 165 175])

(def- res-scales [0.25 0.5 1.0 2.0])
(def- fps-caps [30 60 120 240])

(def- res-actions {:res-25 0 :res-50 1 :res-100 2 :res-200 3})

(defn- cap-label [cap]
  (string cap " fps"))

(defn- set-resolution-scale! [factor]
  (let [viewport ((fbl.render/settings) :viewport)
        w (max 1 (math/round (* factor (viewport 0))))
        h (max 1 (math/round (* factor (viewport 1))))]
    (fbl.render/set-resolution! [w h])))

# Step relative to the engine's live cap (boot may set it via env), so
# the +/- keys and the readback label can never drift apart.
(defn- step-cap! [dir]
  (let [cap ((fbl.render/settings) :fps-cap)]
    (var index 0)
    (var best-diff 1000000)
    (for i 0 (length fps-caps)
      (let [d (math/abs (- (fps-caps i) cap))]
        (when (< d best-diff)
          (set best-diff d)
          (set index i))))
    (set index (min (max (+ index dir) 0) (dec (length fps-caps))))
    (fbl.render/set-fps-cap! (fps-caps index))))

(defn input! []
  (eachp [action index] res-actions
    (when (fbl.input/just-pressed? action)
      (set-resolution-scale! (res-scales index))))
  (when (fbl.input/just-pressed? :fps-up) (step-cap! 1))
  (when (fbl.input/just-pressed? :fps-down) (step-cap! -1))
  (when (fbl.input/just-pressed? :ui-scale-up) (ui/step-scale! 1))
  (when (fbl.input/just-pressed? :ui-scale-down) (ui/step-scale! -1))
  (when (fbl.input/just-pressed? :fog) (fx/toggle-fog!))
  (when (fbl.input/just-pressed? :lens) (fx/toggle-lens!))
  (when (fbl.input/just-pressed? :fog-up) (fx/step-density! 1))
  (when (fbl.input/just-pressed? :fog-down) (fx/step-density! -1)))

(defn draw!
  "Draw the settings panel in overlay UI units."
  []
  (let [rig (fbl.render/settings)
        viewport (rig :viewport)
        resolution (rig :resolution)]
    (fbl.draw/rectangle! [20 150 820 220] panel-bg)
    (fbl.draw/rectangle-wires! [20 150 820 220] panel-border)
    (ui/draw-text! "Graphics settings   G closes" 36 164 24 title-color)
    (ui/draw-text!
      (string "Viewport " (viewport 0) "x" (viewport 1)
              "   Render " (resolution 0) "x" (resolution 1)
              "   FPS cap " (cap-label (rig :fps-cap)))
      36 204 18 ink-color)
    (ui/draw-text!
      (string "UI scale " (ui/scale-label) "   [ / ] adjusts overlay UI")
      36 236 18 ink-color)
    (ui/draw-text! "1 25%   2 50%   3 100%   4 200%   -/+ FPS: 30 60 120 240"
                   36 268 16 hint-color)
    (ui/draw-text!
      (string "Fog " (if (fx/fog-on?) "on" "off")
              " [" (/ (math/round (* 1000 (fx/fog-density))) 1000) "]"
              "   Fisheye " (if (fx/lens-on?) "on" "off"))
      36 304 18 ink-color)
    (ui/draw-text! "F Fog   Up/Down Fog density   L Fisheye" 36 336 16 hint-color)))

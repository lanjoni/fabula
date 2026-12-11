(import fbl/draw :as fbl.draw)
(import fbl/render :as fbl.render)
(import fbl/input :as fbl.input)

(def- panel-color [232 244 246])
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
  (when (fbl.input/just-pressed? :fps-down) (step-cap! -1)))

(defn draw!
  "Draw the settings panel (viewport pixels; the 3D frame beneath may be
  upscaled from the internal render resolution)."
  []
  (let [rig (fbl.render/settings)
        viewport (rig :viewport)
        resolution (rig :resolution)]
    (fbl.draw/text! "Graphics settings   G closes" 20 160 24 title-color)
    (fbl.draw/text!
      (string "Viewport " (viewport 0) "x" (viewport 1)
              "   Render " (resolution 0) "x" (resolution 1)
              "   FPS cap " (cap-label (rig :fps-cap)))
      20 200 20 panel-color)
    (fbl.draw/text! "1 25%   2 50%   3 100%   4 200%   -/+ FPS: 30 60 120 240"
                    20 232 18 hint-color)))

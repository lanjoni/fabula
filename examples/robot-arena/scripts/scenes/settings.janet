(import fbl/draw :as fbl.draw)
(import fbl/render :as fbl.render)
(import fbl/input :as fbl.input)

(def- panel-color [232 244 246])
(def- title-color [147 241 183])
(def- hint-color [150 165 175])

(def- res-scales [0.25 0.5 0.75 1.0])
(def- res-names ["25%" "50%" "75%" "100%"])
(def- fps-caps [0 30 60 120 240])

(var cap-index 2)

(def- res-actions {:res-25 0 :res-50 1 :res-75 2 :res-100 3})

(defn- cap-label [cap]
  (if (zero? cap) "uncapped" (string cap " fps")))

(defn- set-resolution-scale! [factor]
  (let [viewport ((fbl.render/settings) :viewport)
        w (max 1 (math/round (* factor (viewport 0))))
        h (max 1 (math/round (* factor (viewport 1))))]
    (fbl.render/set-resolution! [w h])))

(defn- set-cap-index! [index]
  (set cap-index (mod (+ index (length fps-caps)) (length fps-caps)))
  (fbl.render/set-fps-cap! (fps-caps cap-index)))

(defn input! []
  (eachp [action index] res-actions
    (when (fbl.input/just-pressed? action)
      (set-resolution-scale! (res-scales index))))
  (when (fbl.input/just-pressed? :fps-up)
    (set-cap-index! (+ cap-index 1)))
  (when (fbl.input/just-pressed? :fps-down)
    (set-cap-index! (- cap-index 1)))
  (when (fbl.input/just-pressed? :fps-uncap)
    (set-cap-index! 0)))

(defn draw!
  "Draw the settings panel (viewport pixels; the 3D frame beneath may be
  upscaled from the internal render resolution)."
  []
  (let [rig (fbl.render/settings)
        viewport (rig :viewport)
        resolution (rig :resolution)]
    (fbl.draw/text! "Graphics settings   G closes" 20 130 24 title-color)
    (fbl.draw/text!
      (string "Viewport " (viewport 0) "x" (viewport 1)
              "   Render " (resolution 0) "x" (resolution 1)
              "   FPS cap " (cap-label (rig :fps-cap)))
      20 170 20 panel-color)
    (fbl.draw/text! "1 25%   2 50%   3 75%   4 100%   -/+ FPS   0 uncapped"
                    20 202 18 hint-color)))

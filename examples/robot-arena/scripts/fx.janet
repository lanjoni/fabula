(import fbl/render :as fbl.render)

(def- asset-dir "examples/robot-arena/assets/")
(def- fog-color [0.086 0.125 0.165])
(def- default-fog-density 0.075)
(def- fog-start 11)
(def- fog-step 0.008)
(def- max-fog-density 0.12)
(def- lens-strength 0.32)

(var lens-shader nil)
(var fog-on true)
(var lens-on true)
(var density default-fog-density)

(defn- apply-fog! []
  (if fog-on
    (fbl.render/set-fog! {:color fog-color :density density :start fog-start})
    (fbl.render/set-fog! nil)))

(defn- apply-post! []
  (if lens-on
    (fbl.render/set-post! {:tonemap :aces :aa :fxaa :shader lens-shader})
    (fbl.render/set-post! nil)))

(defn create!
  "Load the fisheye shader and enable the default arena effects."
  []
  (when (nil? lens-shader)
    (set lens-shader
         (fbl.render/load-shader!
           {:vertex (string asset-dir "fisheye.vs")
            :fragment (string asset-dir "fisheye.fs")
            :vertex-es2 (string asset-dir "fisheye.es2.vs")
            :fragment-es2 (string asset-dir "fisheye.es2.fs")}))
    (fbl.render/shader-set! lens-shader {:strength lens-strength}))
  (set fog-on true)
  (set lens-on true)
  (set density default-fog-density)
  (apply-fog!)
  (apply-post!))

(defn destroy!
  "Disable the arena effects and release the fisheye shader."
  []
  (fbl.render/set-fog! nil)
  (fbl.render/set-post! nil)
  (when lens-shader
    (fbl.render/unload-shader! lens-shader))
  (set lens-shader nil))

(defn toggle-fog! []
  (set fog-on (not fog-on))
  (apply-fog!))

(defn toggle-lens! []
  (set lens-on (not lens-on))
  (apply-post!))

(defn step-density!
  "Step the fog density up or down within its safe range."
  [dir]
  (set density
       (min max-fog-density (max fog-step (+ density (* dir fog-step)))))
  (when fog-on (apply-fog!)))

(defn fog-on? [] fog-on)
(defn lens-on? [] lens-on)
(defn fog-density [] density)

(import fbl/render :as fbl.render)

(def- asset-dir "examples/robot-arena/assets/")
(def- fog-settings {:color [0.55 0.65 0.74] :density 0.042})
(def- lens-strength 0.32)

(var lens-shader nil)
(var fog-on true)
(var lens-on true)

(defn- apply-fog! []
  (if fog-on
    (fbl.render/set-fog! fog-settings)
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

(defn fog-on? [] fog-on)
(defn lens-on? [] lens-on)

(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def- asset-dir "examples/effects-demo/assets/")
(def- fog-settings {:color [0.56 0.66 0.78] :density 0.018})
(def- sky-settings {:texture (string asset-dir "sky.png")
                    :top [0.12 0.25 0.5]
                    :horizon [0.7 0.78 0.84]
                    :bottom [0.08 0.1 0.14]})
(def- post-settings {:tonemap :aces :bloom 0.9 :aa :fxaa})
(def- flash-duration 0.7)

(var shader nil)
(var lens-shader nil)
(var lens-on false)
(var point-light nil)
(var fill-light nil)
(var target nil)
(var glass nil)
(var textured nil)
(var portal nil)
(var glow nil)
(var flash 0)
(var flash-shown false)
(var elapsed 0)
(var fog-on true)
(var sky-on true)
(var post-on true)

(fbl.input/configure!
  {:key->action {fbl.keys/space :flash
                 fbl.keys/f :fog
                 fbl.keys/k :sky
                 fbl.keys/p :post
                 fbl.keys/l :lens}})

(defn- apply-flash! [on?]
  (when (not= flash-shown on?)
    (if on?
      (fbl.ent/set-material! target
                             {:tint [1 0.35 0.25 1]
                              :emissive [1 0.1 0.05]
                              :roughness 0.25})
      (fbl.ent/clear-material! target))
    (set flash-shown on?)))

(defn- blink-on? [timer]
  (or (> timer 0.52) (and (> timer 0) (<= timer 0.26))))

(defn- toggle-fog! []
  (set fog-on (not fog-on))
  (if fog-on
    (fbl.render/set-fog! fog-settings)
    (fbl.render/set-fog! nil)))

(defn- toggle-sky! []
  (set sky-on (not sky-on))
  (if sky-on
    (fbl.render/set-skybox! sky-settings)
    (fbl.render/set-skybox! nil)))

(defn- post-props []
  (if lens-on
    (merge post-settings {:shader lens-shader})
    (merge post-settings {:shader false})))

(defn- apply-post! []
  (if post-on
    (fbl.render/set-post! (post-props))
    (fbl.render/set-post! nil)))

(defn- toggle-post! []
  (set post-on (not post-on))
  (apply-post!))

(defn- toggle-lens! []
  (set lens-on (not lens-on))
  (when lens-on (set post-on true))
  (apply-post!))

(fbl.scene/register!
  {:world
   {:create
    (fn []
      (fbl.render/set-ambient! [0.22 0.24 0.28])
      (fbl.render/set-gamma! false)
      (fbl.render/set-fog! fog-settings)
      (fbl.render/set-skybox! sky-settings)
      (fbl.render/set-post! post-settings)
      (set shader
           (fbl.render/load-shader!
             {:vertex (string asset-dir "custom.vs")
              :fragment (string asset-dir "custom.fs")
              :vertex-es2 (string asset-dir "custom.es2.vs")
              :fragment-es2 (string asset-dir "custom.es2.fs")}))
      (set lens-shader
           (fbl.render/load-shader!
             {:vertex (string asset-dir "fisheye.vs")
              :fragment (string asset-dir "fisheye.fs")
              :vertex-es2 (string asset-dir "fisheye.es2.vs")
              :fragment-es2 (string asset-dir "fisheye.es2.fs")}))
      (fbl.render/shader-set! lens-shader {:strength 0.75})
      (set point-light
           (fbl.render/light-add! {:kind :point
                                   :pos [4 5 3]
                                   :color [1 0.88 0.7]
                                   :intensity 2.2
                                   :range 22
                                   :cast-shadows true}))
      (set fill-light
           (fbl.render/light-add! {:kind :directional
                                   :dir [0.3 0.7 0.5]
                                   :color [0.25 0.28 0.34]}))

      (fbl.ent/new! :effects-demo
                    {:mesh (fbl.render/gen-mesh! {:kind :cube :size [24 0.5 24]}
                                                 [0.18 0.22 0.28])
                     :pos [0 -0.25 0]})
      (set target
           (fbl.ent/new! :effects-demo
                         {:mesh (fbl.render/gen-mesh! {:kind :sphere :size [0.9 16 24]}
                                                      [0.65 0.68 0.74])
                          :pos [-4 0.95 0]}))
      (set glass
           (fbl.ent/new! :effects-demo
                         {:mesh (fbl.render/gen-mesh! {:kind :sphere :size [1.0 16 24]}
                                                      [0.75 0.9 1])
                          :pos [0 1.05 0]}))
      (fbl.ent/set-material! glass {:alpha 0.35 :roughness 0.1})
      (set textured
           (fbl.ent/new! :effects-demo
                         {:mesh (fbl.render/gen-mesh! {:kind :cube :size [1.7 1.7 1.7]}
                                                      [1 1 1])
                          :pos [4 0.85 0]}))
      (fbl.ent/set-material! textured
                             {:normal-map (string asset-dir "normal.png")
                              :emissive-map (string asset-dir "emissive.png")
                              :emissive [1 1 1]
                              :roughness-map (string asset-dir "roughness.png")
                              :roughness 1})
      (set glow
           (fbl.ent/new! :effects-demo
                         {:mesh (fbl.render/gen-mesh! {:kind :sphere :size [0.34 12 16]}
                                                      [1 1 1])
                          :pos [2.8 2.6 -2.2]}))
      (fbl.ent/set-material! glow {:emissive [1 0.78 0.32] :tint [1 0.9 0.7 1]})
      (set portal
           (fbl.ent/new! :effects-demo
                         {:mesh (fbl.render/gen-mesh! {:kind :cube :size [1.4 1.4 1.4]}
                                                      [1 1 1])
                          :pos [0 1.1 -4]}))
      (fbl.ent/set-material! portal {:shader shader})
      (fbl.render/shader-set! shader {:pulse 0})
      (fbl.camera/set-mode! :orbit {:center [0 1.6 0]
                                    :distance 15
                                    :yaw 0.55
                                    :pitch 0.26}))
    :update
    (fn [frame]
      (let [dt (frame :delta)]
        (set elapsed (+ elapsed dt))
        (fbl.render/shader-set! shader {:pulse elapsed})
        (set flash (max 0 (- flash dt)))
        (when (fbl.input/just-pressed? :flash)
          (set flash flash-duration))
        (apply-flash! (blink-on? flash))
        (when (fbl.input/just-pressed? :fog) (toggle-fog!))
        (when (fbl.input/just-pressed? :sky) (toggle-sky!))
        (when (fbl.input/just-pressed? :post) (toggle-post!))
        (when (fbl.input/just-pressed? :lens) (toggle-lens!))

        (let [yaw (+ elapsed 0.55)]
          (fbl.ent/set-rot! portal [0 (math/sin (/ yaw 2)) 0 (math/cos (/ yaw 2))]))

        (fbl.draw/text! "Fabula effects demo" 20 18 28 [235 242 248])
        (fbl.draw/text! "Space damage flash   F fog   K skybox   P post   L lens" 20 54 17 [170 190 206])
        (fbl.draw/text! (string "fog " (if fog-on "on" "off")
                                "   skybox " (if sky-on "on" "off")
                                "   post " (if post-on "on" "off")
                                "   lens " (if lens-on "on" "off"))
                        20 80 16 [140 170 190])))
    :destroy
    (fn []
      (fbl.ent/remove-by-origin! :effects-demo)
      (fbl.render/light-remove! point-light)
      (fbl.render/light-remove! fill-light)
      (fbl.render/unload-shader! lens-shader)
      (fbl.render/unload-shader! shader)
      (fbl.render/set-fog! nil)
      (fbl.render/set-skybox! nil)
      (fbl.render/set-post! nil))}})

(fbl.scene/switch! :world)

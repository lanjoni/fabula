(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/nav :as fbl.nav)
(import fbl/phys :as fbl.phys)
(import fbl/render :as fbl.render)

(def size 13)
(def blocker-size [1.25 0.85 1.25])
(def blockers [[-4 0.85 -2] [3 0.85 -3] [-3 0.85 4] [5 0.85 3]])
(def walls [{:pos [-13 0.4 0] :half [0.25 0.4 13]}
            {:pos [13 0.4 0] :half [0.25 0.4 13]}
            {:pos [0 0.4 -13] :half [13 0.4 0.25]}
            {:pos [0 0.4 13] :half [13 0.4 0.25]}])
(def spawns [[-8 0 -8] [0 0 -10] [8 0 -8] [-9 0 2] [9 0 2] [0 0 10]])

(defn- box-soup
  "Make a navmesh obstacle from a box collider."
  [[x y z] [hx hy hz]]
  (let [x0 (- x hx)
        x1 (+ x hx)
        y0 (- y hy)
        y1 (+ y hy)
        z0 (- z hz)
        z1 (+ z hz)]
    {:verts [x0 y0 z0  x1 y0 z0  x1 y0 z1  x0 y0 z1
             x0 y1 z0  x1 y1 z0  x1 y1 z1  x0 y1 z1]
     :tris [0 1 2  0 2 3  4 7 6  4 6 5  0 4 5  0 5 1
            1 5 6  1 6 2  2 6 7  2 7 3  3 7 4  3 4 0]}))

(defn- static-box! [pos half]
  (fbl.phys/body-add! {:origin :arena-world :shape {:kind :box :size half}
                       :pos pos :motion :static}))

(defn create!
  "Build the arena geometry, colliders, and navigation mesh."
  [radius]
  (let [edge (- size 0.25)
        soups @[
          {:verts [(- edge) 0 edge  edge 0 edge  edge 0 (- edge)  (- edge) 0 (- edge)]
           :tris [0 1 2  0 2 3]}]]
    (each pos blockers
      (array/push soups (box-soup pos blocker-size)))
    (fbl.nav/bake! soups {:radius radius})

    (static-box! [0 -0.5 0] [size 0.5 size])
    (each wall walls
      (static-box! (wall :pos) (wall :half)))
    (each pos blockers
      (static-box! pos blocker-size))

    (let [width (* 2 size)
          floor (fbl.render/gen-mesh! {:kind :cube :size [width 1 width]} [0.19 0.29 0.33])
          block (fbl.render/gen-mesh! {:kind :cube :size (map |(* 2 $) blocker-size)}
                                       [0.40 0.52 0.56])
          batch (fbl.render/bake! (map |{:mesh block :pos $} blockers))
          grid-x (fbl.render/gen-mesh! {:kind :cube :size [width 0.02 0.04]} [0.21 0.31 0.34])
          grid-z (fbl.render/gen-mesh! {:kind :cube :size [0.04 0.02 width]} [0.21 0.31 0.34])
          wall-x (fbl.render/gen-mesh! {:kind :cube :size [0.5 0.8 26]} [0.18 0.25 0.29])
          wall-z (fbl.render/gen-mesh! {:kind :cube :size [26 0.8 0.5]} [0.18 0.25 0.29])
          grid-entries-x @[]
          grid-entries-z @[]]
      (for step -12 13
        (array/push grid-entries-x {:mesh grid-x :pos [0 0.012 step]})
        (array/push grid-entries-z {:mesh grid-z :pos [step 0.012 0]}))
      (fbl.ent/new! :arena-world {:mesh floor :pos [0 -0.5 0]})
      (fbl.ent/new! :arena-world {:mesh batch})
      (fbl.ent/new! :arena-world {:mesh (fbl.render/bake! grid-entries-x)})
      (fbl.ent/new! :arena-world {:mesh (fbl.render/bake! grid-entries-z)})
      (each wall walls
        (fbl.ent/new! :arena-world {:mesh (if (= ((wall :half) 0) 0.25) wall-x wall-z)
                                    :pos (wall :pos)}))
      (fbl.render/light-add! {:kind :directional :dir [0.5 0.9 -0.35]
                              :color [1 0.93 0.81]
                              :cast-shadows true}))))

(defn destroy!
  "Release the arena geometry and its light."
  [light]
  (fbl.ent/remove-by-origin! :arena-world)
  (fbl.render/light-remove! light))

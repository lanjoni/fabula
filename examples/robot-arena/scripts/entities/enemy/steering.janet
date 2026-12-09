(import planar :as planar)
(import fbl/ent :as fbl.ent)
(import fbl/nav :as fbl.nav)

(defn route!
  "Refresh the navmesh route to the player."
  [data pos target]
  (let [path (fbl.nav/find-path (planar/at-height pos 0) (planar/at-height target 0))]
    (put data :path (or path []))
    (put data :corner 1)
    (put data :route-delay 0.30)))

(defn chase-direction!
  "Advance reached corners and return the direction of travel."
  [data pos target]
  (let [path (data :path)]
    (while (and (< (data :corner) (length path))
                (< (planar/distance pos (path (data :corner))) 0.28))
      (update data :corner inc))
    (if (< (data :corner) (length path))
      (planar/direction pos (path (data :corner)))
      [0 0])))

(defn steer
  "Steer toward a route corner and away from nearby enemies."
  [state enemy pos direction]
  (var x (direction 0))
  (var z (direction 1))
  (each other (state :enemies)
    (when (not= other enemy)
      (let [near (fbl.ent/get-pos other)
            gap (planar/distance pos near)]
        (when (< gap 1.4)
          (let [[away-x away-z] (planar/direction near pos)
                weight (* 1.35 (- 1 (/ gap 1.4)))]
            (+= x (* weight away-x))
            (+= z (* weight away-z)))))))
  (let [divisor (max 1 (math/sqrt (+ (* x x) (* z z))))]
    [(/ x divisor) (/ z divisor)]))

# CLAUDE.md

## What this is

Support code for the DARPA SubT reference datasets collected by the Army Research Laboratory
(ICRA 2020 paper: J. G. Rogers et al., "Test Your SLAM! The SubT-Tunnel dataset and metric for
mapping", PDF linked from README). The repository holds no SLAM method of its own: it provides
ROS 1 (Melodic) launch files to replay the published rosbags (Tunnel and Urban circuits, 6-33 GB
each, on S3) through several third-party SLAM/VIO systems, and the **artifact-scoring metric**:
`subt_scoring_node` aligns the map to the DARPA frame from 3-4 surveyed fiducials, projects the
hand-coded artifact detections through the mapping system's `map -> <robot>/odom` transform and
reports points scored (within 5 m of a same-class ground-truth artifact), RMSE (3D and 2D) and a
relative RMSE.

## Layout

- `analysis_ws/src/` - catkin workspace that matters:
  - `subt_artifact_report/` - `subt_scoring_node` (scoring/RMSE), `subt_coding_node` /
    `coding.cpp` (artifact marking, apriltag fiducials), `frame_alignment_node`,
    `relative_metric.cpp` (+ gtest `test/test_relative_metric.cpp`).
  - `tf_hijacker/` - strips/replaces TF edges from the bags (e.g. the recorded map->odom).
  - `imu_reframer/` - odometry/TF helper nodes (`distance_traveled_node`, ...).
  - `tunnel_ckt_launch/`, `urban_ckt_launch/` - `remap.launch` (UGV), `uav.launch`; flags
    `odom_only`, `cartographer`, `orbslam`, `msckf`, `vins`, `bor_legoloam`, `kimera`, ...
  - `scd30_co2_humidity_temp/` - message for the CO2 sensor.
  - `.rosinstall` - multisense_ros, realsense-ros (only needed for some flows).
- `algorithm_ws/src/` - bundled LeGO-LOAM-BOR + `.rosinstall` for Cartographer, gtsam, msckf_vio,
  ORB-SLAM2, VINS-Fusion, viso2.
- `kimera_ws/src/.rosinstall` - Kimera stack.
- `data/{tunnel,urban}/` - per-course fiducial surveys (`fiducial_*`), ground truth (`GT/gt_*.csv`),
  coded artifacts per bag (`coded_artifacts/<bag>.artifacts`), `run_commands.txt`, `sample_run.sh`,
  download scripts. Launch files read these via `$(env PWD)`, so run roslaunch from that folder
  with the bag in the same folder.
- `docker/` - upstream `build.bash`/`run.bash` and `subt_reference_datasets_{devel,deploy}/Dockerfile`
  (nvidia/opengl Ubuntu 18.04 + Melodic; deploy clones and builds everything). Upstream also
  points to a prebuilt image `acschang/subt_reference_datasets:urban` (Docker Hub, ~3 GB).

## Build (native, Melodic)

```
cd analysis_ws && catkin init && catkin config --extend /opt/ros/melodic --merge-devel \
  --cmake-args -DCMAKE_BUILD_TYPE=Release && catkin build
```
Deps: apriltag (ros-melodic-apriltag, found by pkg-config), OpenCV, Eigen, tf, cv_bridge,
image_transport, static_transform_mux.

## Run

```
cd data/urban            # bag must be here, named as in coded_artifacts/
roslaunch urban_ckt_launch remap.launch bag:=a_lvl_1.bag odom_only:=true course:=alpha config:=2 \
  initialize_flat:=true rviz:=false
```
Writes `<bag>.<method>.rmse` (Time, residual, points, RMSE, min/max err, 2D variants, relative_RMSE)
in the current folder and prints the same table. Launch ends when the bag finishes.

## Docker (replication)

- `docker/Dockerfile.demo` (ros:melodic-perception-bionic, CPU only) builds the analysis workspace
  packages needed for scoring and the gtest. `docker/demo/run_demo.sh` runs the gtest, downloads
  the first 1.85 GB of `a_lvl_1.bag` (HTTP range), re-indexes it (`docker/demo/prep_prefix.py`)
  and runs the odom-only scoring launch; ends with `[demo] RESULT: PASS|FAIL`.
```
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/jgrogers__subt_reference_datasets:demo .
docker run --rm --name osrr_subt -e NVIDIA_VISIBLE_DEVICES=void -v /path/subt_data:/data \
  osrr/jgrogers__subt_reference_datasets:demo
```
- SLAM back-ends (Cartographer, ORB-SLAM2, LeGO-LOAM, Kimera, ...) are not built in the demo image.

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/jgrogers__subt_reference_datasets:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/jgrogers__subt_reference_datasets:demo osrr/jgrogers__subt_reference_datasets:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).

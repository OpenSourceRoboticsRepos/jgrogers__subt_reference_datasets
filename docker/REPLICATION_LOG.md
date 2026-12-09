---
venue: ICRA
year: 2020
repo: jgrogers__subt_reference_datasets
url: https://bitbucket.org/jgrogers/subt_reference_datasets
commit: 30572b8
paper: "Test Your SLAM! The SubT-Tunnel dataset and metric for mapping (DOI 10.1109/ICRA40945.2020.9197156)"
languages: C++, ROS launch/XML
ros: ROS 1 Melodic
upstream_docker: "Dockerfile works (subt_reference_datasets_devel builds and compiles analysis_ws; deploy variant not tried: builds Cartographer/gtsam/Kimera stack); prebuilt acschang/subt_reference_datasets:urban still on Docker Hub (3.0 GB, not pulled)"
replication_files: CLAUDE.md, docker/Dockerfile.demo, docker/demo/run_demo.sh, docker/demo/prep_prefix.py
base_image: ros:melodic-perception-bionic
gpu_required: "no"
data: downloaded first 1.85 GB of Urban-circuit a_lvl_1.bag (13.8 GB) via HTTP range, re-indexed; repo-bundled fiducials/GT/coded artifacts
demo: gtest of relative_metric + upstream urban_ckt_launch remap.launch odom_only scoring (DARPA-frame fiducial alignment, artifact scoring/RMSE) on the first 206 s of a_lvl_1.bag
run_command: docker build --progress=plain -f docker/Dockerfile.demo -t osrr/jgrogers__subt_reference_datasets:demo . && docker run --rm --name osrr_subt -e NVIDIA_VISIBLE_DEVICES=void -v <data>:/data osrr/jgrogers__subt_reference_datasets:demo
result: success
result_detail: "gtest 3/3 passed; odom-only scoring on a_lvl_1 prefix: DARPA frame aligned from 3 then 4 fiducials, first coded artifact (vent) scored 1/1 with error 1.93 m (2D 1.90 m) < 5 m; [demo] RESULT: PASS"
fixes: bags are 6-33 GB so download only a byte prefix and rebuild the index (zero index_pos + rosbag reindex); refresh expired ROS apt key in the Melodic image; build all analysis_ws packages (remap.launch includes packbot_visualization)
image_size: 2.36 GB
build_minutes: 3
work_minutes: 60
date: "2026-12-09"
---

## Summary

The repository is the support code of the ARL/DARPA SubT reference datasets (ICRA 2020 "Test Your
SLAM!" paper, plus the later Urban-circuit release). Its contribution, besides the data, is the
artifact-based mapping metric implemented by `subt_scoring_node` (package `subt_artifact_report`):
the map is aligned to the surveyed DARPA frame with 3-4 fiducials, then hand-coded artifact
detections are projected through the evaluated mapping system's `map -> <robot>/odom` transform and
scored against ground truth (point if within 5 m of a same-class artifact; RMSE, min/max error, 2D
variants, relative RMSE). The demo image builds the analysis workspace on ROS Melodic, runs the
package gtest and runs the upstream `remap.launch` in the paper's "odometry only" baseline mode on a
1.85 GB prefix of the Urban `a_lvl_1.bag`. The full pipeline ran headless and self-terminated: the
DARPA frame was aligned and the first coded artifact (a vent) scored with 1.93 m error.

## Repository

- Bitbucket `jgrogers/subt_reference_datasets` (mirror of `subtchallenge/subt_reference_datasets`),
  HEAD 30572b8. Paper PDF: https://subt-data.s3.amazonaws.com/SubT_Tunnel_Ckt/ICRA2020_TunnelCktDataset.pdf
- `analysis_ws/src`: scoring/coding nodes, tf_hijacker, imu_reframer, tunnel/urban launch packages.
  `algorithm_ws`: LeGO-LOAM-BOR + `.rosinstall` of Cartographer, ORB-SLAM2, msckf_vio, VINS-Fusion,
  viso2, gtsam. `kimera_ws`: `.rosinstall` of the Kimera stack. `data/{tunnel,urban}`: fiducials,
  ground truth, coded artifacts, run scripts.
- Upstream Docker: `docker/subt_reference_datasets_{devel,deploy}/Dockerfile` (nvidia/opengl
  Ubuntu 18.04 + Melodic) and a prebuilt Docker Hub image `acschang/subt_reference_datasets:urban`.
- Data on S3 is still online (checked 2026-12-09): Tunnel bags 16-33 GB, Urban UGV bags ~14 GB,
  UAV bags 6.2-6.8 GB, Tunnel `support.tgz` OK; Urban `support.tgz` returns 404.

## Steps

1. Read README/launch files; identified `subt_scoring_node` + `remap.launch odom_only:=true` as the
   smallest end-to-end use of the paper's metric (no third-party SLAM needed).
2. Upstream Docker: built `docker/subt_reference_datasets_devel/Dockerfile` unmodified - it still
   builds (base image pulls, the `apt-key adv` keyserver fetch works). Inside it, `catkin build` of
   `analysis_ws` succeeded (9/9 packages). The `deploy` variant (clones the repo and builds
   Cartographer/abseil, gtsam, Kimera, opencv3_catkin) was not attempted within the time box.
   The prebuilt Docker Hub image `acschang/subt_reference_datasets:urban` exists (3.0 GB, 2021);
   its pull was cancelled because bandwidth was needed for the data.
3. Data: smallest bag is 6.2 GB, so I wrote a probe that reads the bag header and the index at the
   end of each S3 bag via HTTP range requests to map timestamps to byte offsets. For `a_lvl_1.bag`
   the 4 fiducials are coded within +116 s (1.0 GB) and the first artifact (vent) at +195 s
   (1.74 GB), so the first 1.85 GB is enough (sr_B_route1 would need 2.7 GB for one artifact).
   Download was slow (~1.5 MB/s), so it is done with 8 parallel range requests; slices were
   verified against S3 by md5.
4. A byte prefix is not a valid indexed bag (header `index_pos` points beyond EOF).
   `docker/demo/prep_prefix.py` zeroes `index_pos` and runs rosbag's reindex: 2921 bz2 chunks,
   206 s, 442 292 messages (~3.5 min CPU).
5. Wrote `docker/Dockerfile.demo` on `ros:melodic-perception-bionic` (ROS apt key refreshed from
   ros/rosdistro). First version built only the needed packages; run failed with
   `Resource not found: packbot_visualization` (remap.launch always includes its mesh publisher) ->
   build the whole analysis_ws. Second run: PASS.
6. Upstream `distance_traveled_node` prints an error every second until the DARPA frame exists;
   the demo filters those lines from the console (full log kept in `/tmp/launch.log` in the container).

## Result

Final run (`docker run ... osrr/jgrogers__subt_reference_datasets:demo`, 3.6 min with the reindexed
bag cached in /data; rate 1.0, `--cpus=3`, no GPU):

```
[  PASSED  ] 3 tests.                      (relative_metric-test)
reindexed 2921 chunks -> /data/a_lvl_1_prefix.bag
duration:     3:26s (206s)
...
DARPA frame points / Map frame points in darpa frame       (3 fiducials, then 4 after fiducial_7)
0.507704 0.721998 0.42127 3.87203
0.635135 -1.01976 1.74898 19.7357
2.68422 1.08469 0.640641 1.01995
Currently seeing a vent at location 14.7728, 11.9849, 2.46726
Comparing to same type of artifact at 15.817, 13.571, 2.14
Dist 1.92697
 A point scored with residual error of 1.92697
A point scored if we limit to xy plane with residual error of 1.89897
REQUIRED process [bagplay-4] has died! process has finished cleanly  -> launch shutdown
[demo] ---- scoring table (/work/a_lvl_1.bag.odom_only.rmse) ----
Time        residual    points      RMSE        min_err     max_err     residual2d  points2d    RMSE2d      min_err2d   max_err2d   relative_RMSE
130.857     1.92697     1           1.92697     1.92697     1.92697     1.89897     1           1.89897     1.89897     1.89897     4.15018e-07
[demo] gtest_ok=1 darpa_alignments=2 scored_reports=1 points_scored_msgs=1
[demo] RESULT: PASS
```

The paper's Table I reports scores/RMSE for the Tunnel bags over full runs (e.g. OmniMapper 8/8,
RMSE 1.12 m); the 1-artifact prefix result is not directly comparable, but the metric pipeline
(fiducial alignment -> projection -> class-matched scoring -> RMSE table) behaves as described.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/jgrogers__subt_reference_datasets.git
cd jgrogers__subt_reference_datasets
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/jgrogers__subt_reference_datasets:demo .
mkdir -p <data>
docker run --rm --name osrr_subt -e NVIDIA_VISIBLE_DEVICES=void -v <data>:/data \
    osrr/jgrogers__subt_reference_datasets:demo
```
The first run downloads 1.85 GB from S3 into `<data>` and re-indexes it (`a_lvl_1_prefix.bag`,
1.7 GB); later runs reuse it. With a complete `a_lvl_1.bag` in `<data>`, add `-e FULL_BAG=1`
(and optionally `-e RATE=0.5`) to score all coded artifacts of the run.

## Limitations / notes

- Only the metric/odometry-only baseline is replicated; the SLAM back-ends compared in the paper
  (Cartographer, ORB-SLAM2, OmniMapper (not public), MSCKF, VINS, LeGO-LOAM, Kimera) were not built.
- Only a 206 s prefix of one Urban bag (1 scored artifact) was used because of the 2 GB data limit;
  the Tunnel-circuit bags of the paper's Table I need >= 2.7 GB for even one artifact.
- `subt_scoring_node` logs "Received a new version of frame fiducial_X" because the coded artifact
  file lists the fiducials twice; harmless upstream behaviour.
- Urban `support.tgz` link in README is dead (404); Tunnel support data still downloads.
- No GPU used; upstream Dockerfiles target nvidia/opengl only for RViz.

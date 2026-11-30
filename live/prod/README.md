# prod

The production environment: the same modules as [`live/dev`](../dev/), applied in the same order (`network` → `cluster` → `platform`), with production's values. State: `prod/<layer>/terraform.tfstate`. How to run a layer: [the main README](../../README.md#run-a-layer).

| | dev | prod | Why |
|---|---|---|---|
| VPC | `bagel-dev`, `10.10.0.0/16` | `bagel-prod`, `10.20.0.0/16` | Separate networks; the ranges don't overlap, so both can be peered to the VPN later. |
| Cluster | `bagel-dev` | `bagel-prod` | Production doesn't share a cluster, nodes or upgrades with anything else. |
| Nodes | 3 Spot (`t3.medium`, `t3a.medium`) | 2 on-demand `t3.medium`, one per zone | No Spot interruptions in production. |
| Environments | `dev`, `staging` | `production` | |
| Secret readers | `dev/*`, `staging/*`, `bagel-dev/external-dns/*` | `production/*`, `bagel-prod/external-dns/*` | Each namespace reads only its own environment's secrets. |
| ArgoCD accounts | `developer`: can sync `bagel-dev` and `bagel-staging` | `developer`: read-only; `release-manager`: can sync `bagel-production` | Production changes only when a release manager syncs it. |

The root Application is `argo/prod-root.yaml` in [bagel-argo-configs](https://github.com/Ziv-Vek/bagel-argo-configs); `bagel-production` syncs by hand.

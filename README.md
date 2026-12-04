# Bandwidth Tracker

A small logger that runs on your router and records how much of your internet connection is in use **at the same moment**, plus a live display for a spare tablet. It answers one question: do you use the speed you pay for, or could you drop to a cheaper plan?

![The dashboard: a starfield with the current download and upload speeds](dashboard/screenshot.png)

## Why peaks, not totals

A monthly total is useful for data caps and useless for choosing a speed. You can download terabytes in a month and never come close to the top speed of the line. What matters is the peak.

Most tools hide it. They report five-minute averages, so a 30-second burst at 1,500 Mbps shows up as a sleepy 150. This one samples every 5 seconds and keeps the highest reading for each hour.

It only reads byte counters the kernel already keeps. It never inspects traffic, so it can't say who is using the connection, and it doesn't slow the line down while measuring it.

## What you need

- A router running **OpenWrt**, or firmware based on it such as GL.iNet's. Stock firmware from other brands won't work: there is no shell to run it in.
- Root SSH access to the router.
- A computer with `bash` and `ssh`.

## Install the logger

Find your WAN interface by running `ip route | grep default` on the router. The default here is `eth1`.

```bash
IFACE=eth1 ROUTER=root@192.168.1.1 ./scripts/deploy.sh
```

It installs a service that starts on boot and restarts itself if it dies. To sign in with a password instead of a key, set `SSHPASS` in your environment and add `SSH_CMD="sshpass -e ssh"`.

## Get the verdict

Let it run for a week or two, then:

```bash
ROUTER=root@192.168.1.1 ./scripts/analyze.sh
```

```
Hours logged:             336  (~14.0 days)
Total down / up:          412.7 GB / 38.1 GB
Peak download (any 5s):   612 Mbps
Peak upload   (any 5s):   430 Mbps
5s windows >= 500 Mbps:   18
5s windows >= 750 Mbps:   0
5s windows >= 940 Mbps:   0   <-- the 1G-vs-2G decider
-----------------------------------------------------------
VERDICT: nothing ever sustained >1 Gbps. A 1 Gbps plan would feel
         identical to 2 Gbps here -> DOWNGRADE and save the money.
```

Those are made-up numbers. The verdict is written for choosing between 1 and 2 Gbps. For another choice, look at the peaks and the 500 and 750 counts, or change the thresholds in `src/wanmon.sh` and `scripts/analyze.sh`.

The log is `/root/wanmon/wanmon.csv` on the router, one row per hour:

| column | meaning |
|---|---|
| `hour` | `YYYY-MM-DDTHH`, in the router's time zone |
| `down_GB`, `up_GB` | total moved that hour |
| `peak_down_mbps`, `peak_up_mbps` | highest 5-second reading |
| `samples` | readings taken, about 720 in a full hour |
| `n_ge500`, `n_ge750`, `n_ge940` | how many download readings reached 500, 750 and 940 Mbps |

## The dashboard

A full-screen page with the current speeds and the last three minutes, over a starfield that moves faster as the connection gets busier and jumps to hyperspace near a gigabit. It is one file with no dependencies, so it still loads when the internet is down, and says so.

Try it without a router: open `dashboard/www/index.html?demo` in a browser, or `?demo=low` for a quiet connection.

To put it on the router, with your plan speed in Mbps as `CAP`:

```bash
CAP=1000 IFACE=eth1 ROUTER=root@192.168.1.1 ./scripts/deploy-dashboard.sh
```

Then open `http://<router address>:8088/` on the tablet and add it to the home screen. The page has no password, so anyone on your network can see it. OpenWrt's default firewall keeps it off the internet; don't open port 8088 to the outside.

## Limits

- Bursts shorter than 5 seconds are smoothed out. They don't justify a faster plan.
- Only internet traffic counts. Copies between devices at home never cross the WAN port.
- A factory reset, and some firmware upgrades, wipe it. Run the deploy scripts again.

## Uninstall

```bash
ssh root@192.168.1.1 'for s in wanmon wandash; do /etc/init.d/$s stop; /etc/init.d/$s disable; rm -f /etc/init.d/$s; done; rm -rf /root/wanmon /tmp/wandash'
```

## License

MIT. See [LICENSE](LICENSE).

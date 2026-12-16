from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import network_status as net


def done(stdout="", returncode=0, stderr=""):
    return subprocess.CompletedProcess([], returncode, stdout, stderr)


class Parsing(unittest.TestCase):
    def test_terse_lines_keep_escaped_colons_and_backslashes(self):
        self.assertEqual(net.split_terse(r"Casa\: 5G:abc:vpn:yes"), ["Casa: 5G", "abc", "vpn", "yes"])
        self.assertEqual(net.split_terse(r"a\\b:c"), ["a\\b", "c"])

    def test_default_device_skips_downed_links_and_prefers_lowest_metric(self):
        routes = [
            {"dst": "default", "dev": "br0", "metric": 425, "flags": ["linkdown"]},
            {"dst": "default", "dev": "wlan0", "metric": 600, "flags": []},
            {"dst": "default", "dev": "enp3s0", "metric": 100, "flags": []},
        ]
        self.assertEqual(net.default_device(routes), "enp3s0")
        self.assertIsNone(net.default_device([routes[0]]))

    def test_first_connected_ignores_virtual_devices(self):
        output = "tailscale0:tun:connected (externally)\nwlan0:wifi:connected\n"
        self.assertEqual(net.first_connected(output), "wlan0")

    def test_device_details_drop_link_local_ipv6(self):
        output = "\n".join([
            "GENERAL.TYPE:ethernet",
            "GENERAL.CONNECTION:Conexão cabeada 1",
            "IP4.ADDRESS[1]:192.168.0.10/24",
            "IP4.GATEWAY:192.168.0.1",
            "IP4.DNS[1]:1.1.1.1",
            "IP6.ADDRESS[1]:2804:91a8:64::1/64",
            "IP6.ADDRESS[2]:fe80::1/64",
            "IP6.DNS[1]:2606:4700::1111",
        ])
        self.assertEqual(net.parse_device(output), {
            "type": "ethernet", "connection": "Conexão cabeada 1", "ipv4": "192.168.0.10/24",
            "gateway": "192.168.0.1", "ipv6": ["2804:91a8:64::1/64"],
            "dns": ["1.1.1.1", "2606:4700::1111"],
        })

    def test_missing_values_stay_empty(self):
        details = net.parse_device("GENERAL.TYPE:wifi\nIP4.GATEWAY:--\n")
        self.assertEqual((details["type"], details["gateway"]), ("wifi", ""))

    def test_only_vpn_and_wireguard_profiles_are_listed_active_first(self):
        output = "\n".join([
            "Conexão cabeada 1:u1:802-3-ethernet:yes",
            "tailscale0:u2:tun:yes",
            "Trabalho:u3:vpn:no",
            "wg-casa:u4:wireguard:yes",
        ])
        self.assertEqual([v["name"] for v in net.parse_vpns(output)], ["wg-casa", "Trabalho"])

    def test_tailscale_peers_exit_nodes_and_current_exit(self):
        data = {
            "BackendState": "Running",
            "TailscaleIPs": ["fd7a:115c:a1e0::1", "100.64.0.1"],
            "Peer": {
                "a": {"HostName": "umbrel", "TailscaleIPs": ["100.64.0.2"], "Online": False, "OS": "linux"},
                "b": {"HostName": "vps", "TailscaleIPs": ["100.64.0.3"], "Online": True, "OS": "linux",
                      "ExitNodeOption": True, "ExitNode": True},
            },
        }
        status = net.parse_tailscale(data)
        self.assertEqual(status["ip"], "100.64.0.1")
        self.assertEqual([p["name"] for p in status["peers"]], ["vps", "umbrel"])
        self.assertEqual([p["ip"] for p in status["exitNodes"]], ["100.64.0.3"])
        self.assertEqual(status["exitNode"]["name"], "vps")

    def test_warp_status_line(self):
        self.assertEqual(net.parse_warp("Status update: Connected\nNetwork: healthy\n"), "Connected")
        self.assertEqual(net.parse_warp("Error: daemon not running"), "Unavailable")


class Status(unittest.TestCase):
    def test_missing_tools_are_reported_as_absent(self):
        with patch.object(net.shutil, "which", return_value=None):
            self.assertIsNone(net.tailscale_status())
            self.assertIsNone(net.warp_status())

    def test_tailscale_daemon_down_is_unavailable(self):
        with patch.object(net.shutil, "which", return_value="/usr/bin/tailscale"), \
                patch.object(net, "run", return_value=done("", 1, "failed to connect")):
            self.assertEqual(net.tailscale_status()["state"], "Unavailable")

    def test_no_route_and_no_device_means_offline(self):
        with patch.object(net, "run", side_effect=[done("[]"), done("lo:loopback:connected (externally)\n")]):
            self.assertIsNone(net.primary_status())


class Actions(unittest.TestCase):
    def test_known_actions_map_to_fixed_commands(self):
        uuid = "e5543435-57a9-42f8-a1cc-78db10dfa96e"
        cases = {
            ("tailscale", "up"): ["tailscale", "up"],
            ("tailscale", "exit-node", "100.64.0.3"): ["tailscale", "set", "--exit-node=100.64.0.3"],
            ("tailscale", "exit-node"): ["tailscale", "set", "--exit-node="],
            ("warp", "disconnect"): ["warp-cli", "--accept-tos", "disconnect"],
            ("vpn", "up", uuid): ["nmcli", "connection", "up", "uuid", uuid],
        }
        for argv, command in cases.items():
            with self.subTest(argv=argv):
                self.assertEqual(net.action_command(list(argv)), command)

    def test_rejects_unknown_actions_and_unsafe_arguments(self):
        for argv in (["tailscale", "logout"], ["tailscale", "exit-node", "--accept-routes"],
                     ["vpn", "up", "--ask"], ["warp", "delete"], ["rm", "-rf"]):
            with self.subTest(argv=argv), self.assertRaises(ValueError):
                net.action_command(argv)

    def test_failed_command_reports_its_last_error_line(self):
        with patch.object(net, "run", return_value=done("", 1, "warning\nError: not permitted\n")):
            self.assertEqual(net.act(["warp", "connect"]), {"ok": False, "error": "Error: not permitted"})


if __name__ == "__main__":
    unittest.main()

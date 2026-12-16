import contextlib
import io
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import wifi_enterprise as wifi


class EnterpriseConnections(unittest.TestCase):
    def options(self, **overrides):
        return {"ssid": "Universidade: Wi-Fi", "identity": "aluno@example.edu",
                "password": "spaces ' \" $() \\ ç", **overrides}

    def test_eap_methods_create_valid_networkmanager_profiles(self):
        for eap, phases in (("peap", ("mschapv2", "gtc")),
                            ("ttls", ("mschapv2", "pap", "chap", "mschap", "gtc"))):
            for phase in phases:
                with self.subTest(eap=eap, phase=phase):
                    connection = wifi.build_connection(self.options(eap=eap, phase2=phase))
                    self.assertTrue(connection.verify())
                    self.assertEqual(connection.get_setting_wireless_security().get_key_mgmt(), "wpa-eap")

    def test_new_profiles_validate_server_and_preserve_credentials_exactly(self):
        data = self.options()
        auth = wifi.build_connection(data).get_setting_802_1x()
        self.assertTrue(auth.get_system_ca_certs())
        self.assertEqual(auth.get_password(), data["password"])

    def test_saved_profile_keeps_uuid_authentication_and_certificate_settings(self):
        original = wifi.build_connection(self.options(eap="ttls", phase2="pap", caMode="none",
                                                    domain="auth.example.edu",
                                                    anonymousIdentity="anonymous@example.edu"))
        original.get_setting_802_1x().props.phase1_peapver = "0"
        updated = wifi.build_connection(self.options(identity="outro@example.edu", password="new"), original)
        auth = updated.get_setting_802_1x()
        self.assertEqual(updated.get_uuid(), original.get_uuid())
        self.assertEqual(auth.get_eap_method(0), "ttls")
        self.assertEqual(auth.get_phase2_auth(), "pap")
        self.assertEqual(auth.get_domain_suffix_match(), "auth.example.edu")
        self.assertEqual(auth.get_anonymous_identity(), "anonymous@example.edu")
        self.assertEqual(auth.get_phase1_peapver(), "0")
        self.assertFalse(auth.get_system_ca_certs())
        self.assertEqual(auth.get_password(), "new")
        self.assertNotEqual(original.get_setting_802_1x().get_password(), "new")

    def test_missing_or_invalid_inputs_do_not_downgrade_validation(self):
        for override in ({"identity": " "}, {"password": ""}, {"eap": "tls"},
                         {"eap": "peap", "phase2": "pap"}, {"caMode": "invalid"},
                         {"caMode": "file", "caCert": "relative.pem"},
                         {"caMode": "file", "caCert": "/nonexistent/certificate.pem"}):
            with self.subTest(override=override), self.assertRaises(wifi.InputError):
                wifi.build_connection(self.options(**override))

    def test_inspection_never_includes_secrets(self):
        profile = wifi.build_connection(self.options())
        metadata = wifi.profile_info(profile)
        self.assertNotIn("password", metadata)
        self.assertNotIn(self.options()["password"], json.dumps(metadata))

    def test_library_errors_do_not_expose_credentials(self):
        stdout = io.StringIO()
        with patch.object(sys, "stdin", io.StringIO("{}\n")), contextlib.redirect_stdout(stdout):
            with patch.object(wifi, "handle", side_effect=wifi.GLib.Error("secret password")):
                wifi.main()
        result = json.loads(stdout.getvalue())
        self.assertFalse(result["ok"])
        self.assertNotIn("secret password", stdout.getvalue())


if __name__ == "__main__":
    unittest.main()

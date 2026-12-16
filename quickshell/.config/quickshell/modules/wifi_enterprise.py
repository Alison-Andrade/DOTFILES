"""802.1X bridge for Wifi.qml. Requests (including secrets) travel over stdin.

Requires the system Python's PyGObject and NetworkManager introspection bindings.
Never print requests, connection settings, or raw libnm errors: they may contain secrets.
"""

import json
import sys
import uuid

import gi

gi.require_version("NM", "1.0")
from gi.repository import Gio, GLib, NM


class InputError(Exception):
    pass


def matching_profile(device, ssid):
    active = device.get_active_connection()
    profiles = list(device.get_available_connections())
    if active and active.get_connection() in profiles:
        profiles.remove(active.get_connection())
        profiles.insert(0, active.get_connection())
    for profile in profiles:
        wireless = profile.get_setting_wireless()
        if (wireless and wireless.get_ssid()
                and bytes(wireless.get_ssid().get_data()) == ssid.encode("utf-8")
                and profile.get_setting_802_1x()):
            return profile
    return None


def profile_info(profile):
    if not profile:
        return {"uuid": "", "identity": "", "supported": True}
    auth = profile.get_setting_802_1x()
    eap = auth.get_eap_method(0) if auth.get_num_eap_methods() else ""
    return {
        "uuid": profile.get_uuid(),
        "identity": auth.get_identity() or "",
        "supported": eap in ("peap", "ttls"),
        "eap": eap,
    }


def build_connection(data, profile=None):
    identity = data.get("identity", "").strip()
    password = data.get("password", "")
    if not identity or not password:
        raise InputError("Informe a identidade e a senha da instituição.")

    if profile:
        if not profile_info(profile)["supported"]:
            raise InputError("Edite este método EAP no gerenciador de conexões.")
        connection = NM.SimpleConnection.new_clone(profile)
        auth = connection.get_setting_802_1x()
    else:
        eap = data.get("eap", "peap")
        phase2 = data.get("phase2", "mschapv2")
        if eap not in ("peap", "ttls") or phase2 not in (
                ("mschapv2", "gtc") if eap == "peap" else ("mschapv2", "pap", "chap", "mschap", "gtc")):
            raise InputError("Método de autenticação inválido.")
        connection = NM.SimpleConnection.new()
        general = NM.SettingConnection.new()
        general.props.id = data["ssid"]
        general.props.uuid = str(uuid.uuid4())
        general.props.type = "802-11-wireless"
        connection.add_setting(general)
        wireless = NM.SettingWireless.new()
        wireless.props.ssid = GLib.Bytes.new(data["ssid"].encode("utf-8"))
        wireless.props.mode = "infrastructure"
        connection.add_setting(wireless)
        security = NM.SettingWirelessSecurity.new()
        security.props.key_mgmt = "wpa-eap"
        connection.add_setting(security)
        auth = NM.Setting8021x.new()
        auth.add_eap_method(eap)
        auth.props.phase2_auth = phase2
        auth.props.anonymous_identity = data.get("anonymousIdentity", "").strip() or None
        auth.props.domain_suffix_match = data.get("domain", "").strip() or None
        ca_mode = data.get("caMode", "system")
        if ca_mode == "system":
            auth.props.system_ca_certs = True
        elif ca_mode == "file":
            path = data.get("caCert", "").strip()
            if not path.startswith("/"):
                raise InputError("Informe o caminho absoluto do certificado CA.")
            try:
                auth.set_ca_cert(path, NM.Setting8021xCKScheme.PATH,
                                 NM.Setting8021xCKFormat.UNKNOWN)
            except GLib.Error:
                raise InputError("Não foi possível ler o certificado CA informado.") from None
        elif ca_mode != "none":
            raise InputError("Opção de certificado inválida.")
        connection.add_setting(auth)
        for setting_type in (NM.SettingIP4Config, NM.SettingIP6Config):
            setting = setting_type.new()
            setting.props.method = "auto"
            connection.add_setting(setting)

    auth.props.identity = identity
    auth.props.password = password
    auth.props.password_flags = NM.SettingSecretFlags.NONE
    connection.normalize()
    connection.verify()
    return connection


def connect(client, device, connection, profile):
    loop = GLib.MainLoop()
    cancellable = Gio.Cancellable()
    result = {"ok": False, "error": "Não foi possível conectar. Verifique as credenciais e as opções EAP/CA."}

    def finish(ok=False, error=None):
        result["ok"] = ok
        if ok:
            result.pop("error", None)
        elif error:
            result["error"] = error
        loop.quit()

    def state_changed(active, *_args):
        state = active.get_state()
        if state == NM.ActiveConnectionState.ACTIVATED:
            finish(True)
        elif state == NM.ActiveConnectionState.DEACTIVATED:
            finish()

    def activated(source, response, _data):
        try:
            active = (source.activate_connection_finish(response) if profile
                      else source.add_and_activate_connection_finish(response))
            active.connect("state-changed", state_changed)
            state_changed(active)
        except GLib.Error:
            finish()

    def updated(source, response, _data):
        try:
            source.update2_finish(response)
            client.activate_connection_async(profile, device, None, cancellable, activated, None)
        except GLib.Error:
            finish(error="Não foi possível salvar o perfil. Verifique as permissões no NetworkManager.")

    def timeout():
        cancellable.cancel()
        finish(error="A conexão demorou demais. Verifique as credenciais e tente novamente.")
        return GLib.SOURCE_REMOVE

    timer = GLib.timeout_add_seconds(60, timeout)
    if profile:
        profile.update2(connection.to_dbus(NM.ConnectionSerializationFlags.ALL),
                        NM.SettingsUpdate2Flags.TO_DISK, None, cancellable, updated, None)
    else:
        client.add_and_activate_connection_async(connection, device, None, cancellable, activated, None)
    loop.run()
    if not cancellable.is_cancelled():
        GLib.source_remove(timer)
    return result


def handle(data):
    client = NM.Client.new(None)
    device = client.get_device_by_iface(data["interface"])
    if not isinstance(device, NM.DeviceWifi):
        raise InputError("Adaptador Wi-Fi indisponível.")
    profile = matching_profile(device, data["ssid"])
    if data["action"] == "inspect":
        return {"ok": True, **profile_info(profile)}
    if data["action"] != "connect":
        raise InputError("Operação inválida.")
    # Never overwrite a profile that appeared/changed while the form was open.
    if (profile.get_uuid() if profile else "") != data.get("uuid", ""):
        raise InputError("O perfil da rede mudou. Selecione a rede novamente.")
    return connect(client, device, build_connection(data, profile), profile)


def main():
    try:
        result = handle(json.loads(sys.stdin.readline()))
    except InputError as error:
        result = {"ok": False, "error": str(error)}
    except (GLib.Error, ValueError, TypeError, KeyError):
        result = {"ok": False, "error": "Não foi possível acessar o NetworkManager ou ler a configuração."}
    print(json.dumps(result), flush=True)


if __name__ == "__main__":
    main()

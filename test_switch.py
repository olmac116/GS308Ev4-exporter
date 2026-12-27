import os

import py_netgear_plus
from dotenv import load_dotenv

load_dotenv()


SWITCH_IP = os.environ["SWITCH_IP"]
PASSWORD = os.environ["SWITCH_PASSWORD"]


sw = py_netgear_plus.NetgearSwitchConnector(SWITCH_IP, PASSWORD)

try:
    sw.autodetect_model()
    sw.get_login_cookie()

    data = sw.get_switch_infos()

    print("\n--- Parsed cumulative counters ---")
    for port in range(1, 9):
        print(
            f"Port {port}: "
            f"RX={data.get(f'port_{port}_sum_rx_mbytes')} MB, "
            f"TX={data.get(f'port_{port}_sum_tx_mbytes')} MB"
        )

    print("Model:", sw.switch_model.MODEL_NAME)
    print("Firmware:", data.get("switch_firmware"))
    print("\nPort statistics:")

    for port in range(1, 9):
        print(f"\nPort {port}:")
        for key in (
            f"port_{port}_sum_rx_mbytes",
            f"port_{port}_sum_tx_mbytes",
            f"port_{port}_crc_errors",
            f"port_{port}_status",
        ):
            print(f"  {key}: {data.get(key, 'MISSING')}")

finally:
    sw.delete_login_cookie()

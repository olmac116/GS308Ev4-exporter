import logging
import os

import py_netgear_plus
from dotenv import load_dotenv
from prometheus_client import REGISTRY, start_http_server
from prometheus_client.core import CounterMetricFamily, GaugeMetricFamily

load_dotenv()

SWITCH_IP = os.environ["SWITCH_IP"]
EXPORTER_PORT = int(os.environ["EXPORTER_PORT"])

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
)
logger = logging.getLogger("netgear-exporter")


class NetgearCollector:
    def __init__(self):
        password = os.environ["SWITCH_PASSWORD"]

        self.switch = py_netgear_plus.NetgearSwitchConnector(
            SWITCH_IP,
            password,
        )

        self.switch.autodetect_model()
        self.switch.get_login_cookie()

        logger.info(
            "Connected to %s (%s)",
            SWITCH_IP,
            self.switch.switch_model.MODEL_NAME,
        )

    def collect(self):
        try:
            data = self.switch.get_switch_infos()
            raw = self.switch._previous_data

            rx = CounterMetricFamily(
                "netgear_port_receive_bytes",
                "Total bytes received by each switch port.",
                labels=["port"],
            )

            tx = CounterMetricFamily(
                "netgear_port_transmit_bytes",
                "Total bytes transmitted by each switch port.",
                labels=["port"],
            )

            crc = CounterMetricFamily(
                "netgear_port_crc_errors",
                "Total CRC errors reported for each switch port.",
                labels=["port"],
            )

            status = GaugeMetricFamily(
                "netgear_port_link_status",
                "Port link status: 1=connected, 0=disconnected.",
                labels=["port"],
            )

            for port in range(1, 9):
                index = port - 1
                label = str(port)

                rx.add_metric(
                    [label],
                    raw["sum_rx"][index],
                )

                tx.add_metric(
                    [label],
                    raw["sum_tx"][index],
                )

                crc.add_metric(
                    [label],
                    raw["crc_errors"][index],
                )

                connected = data.get(f"port_{port}_status") == "on"

                status.add_metric(
                    [label],
                    1 if connected else 0,
                )

            yield rx
            yield tx
            yield crc
            yield status

            yield GaugeMetricFamily(
                "netgear_exporter_up",
                "Whether the latest switch collection succeeded.",
                value=1,
            )

        except Exception:
            logger.exception("Failed to collect switch statistics")

            yield GaugeMetricFamily(
                "netgear_exporter_up",
                "Whether the latest switch collection succeeded.",
                value=0,
            )


if __name__ == "__main__":
    collector = NetgearCollector()
    REGISTRY.register(collector)

    logger.info("Exporter listening on port %s", EXPORTER_PORT)
    start_http_server(EXPORTER_PORT)

    try:
        import threading

        threading.Event().wait()
    except KeyboardInterrupt:
        logger.info("Stopping exporter")
        collector.switch.delete_login_cookie()

# producers/kinesis_producer.py
from collections import Counter
from datetime import datetime, timezone
import json
import os
import random
import uuid

import boto3

ENDPOINT_URL = os.getenv("AWS_ENDPOINT_URL", "http://localhost:4566")
REGION_NAME = os.getenv("AWS_REGION", "us-east-1")
STREAM_NAME = os.getenv("KINESIS_STREAM_NAME", "telemetry-events-dev")

TOTAL_RECORDS = 100
DISTINCT_USERS = 25


def get_kinesis_client():
    """Inicializa y devuelve un cliente Boto3 de Kinesis apuntando a LocalStack."""
    return boto3.client(
        "kinesis",
        region_name=REGION_NAME,
        endpoint_url=ENDPOINT_URL,
        aws_access_key_id=os.getenv("AWS_ACCESS_KEY_ID", "test"),
        aws_secret_access_key=os.getenv("AWS_SECRET_ACCESS_KEY", "test"),
    )


def build_telemetry_events(total_records: int, distinct_users: int) -> list[dict]:
    """Construye eventos de telemetría de sensores distribuidos en N user_id distintos."""
    user_ids = [f"user-{i:03d}" for i in range(1, distinct_users + 1)]
    sensor_types = ["temperature", "humidity", "pressure", "vibration"]
    locations = ["plant-north", "plant-south", "warehouse-a", "warehouse-b"]

    events = []
    for idx in range(total_records):
        user_id = user_ids[idx % distinct_users]
        sensor_type = random.choice(sensor_types)

        payload = {
            "event_id": str(uuid.uuid4()),
            "user_id": user_id,
            "sensor_id": f"sensor-{sensor_type[:4]}-{(idx % 10) + 1:02d}",
            "metric": sensor_type,
            "value": round(random.uniform(18.0, 85.0), 2),
            "unit": {
                "temperature": "C",
                "humidity": "%",
                "pressure": "hPa",
                "vibration": "mm/s",
            }[sensor_type],
            "location": random.choice(locations),
            "timestamp": datetime.now(timezone.utc).isoformat(),
        }

        events.append({
            # Se añade '\n' para que Firehose concatene registros JSONL limpios en S3
            "Data": (json.dumps(payload) + "\n").encode("utf-8"),
            "PartitionKey": user_id,
        })

    return events


def send_records_and_measure_shards(client, stream_name: str, records: list[dict]) -> None:
    """Envía el lote usando put_records y contabiliza cuántos registros recibió cada ShardId."""
    response = client.put_records(
        StreamName=stream_name,
        Records=records,
    )

    failed_count = response.get("FailedRecordCount", 0)
    shard_counts = Counter()

    for entry in response.get("Records", []):
        if "ShardId" in entry:
            shard_counts[entry["ShardId"]] += 1

    total_sent = sum(shard_counts.values())

    print(f"\nStream destino: {stream_name}")
    print(f"Registros enviados exitosamente: {total_sent}/{len(records)} (Fallidos: {failed_count})")
    print(f"Claves de partición distintas utilizadas: {DISTINCT_USERS} (user-001 .. user-{DISTINCT_USERS:03d})\n")
    print("### Distribución de registros por ShardId (copiar al README.md)\n")
    print("| ShardId | Registros Recibidos | Porcentaje (%) |")
    print("| :--- | :---: | :---: |")

    for shard_id in sorted(shard_counts.keys()):
        count = shard_counts[shard_id]
        pct = (count / total_sent * 100) if total_sent else 0.0
        print(f"| `{shard_id}` | {count} | {pct:.1f}% |")

    print(f"| **Total** | **{total_sent}** | **100.0%** |\n")


if __name__ == "__main__":
    kinesis_client = get_kinesis_client()
    telemetry_batch = build_telemetry_events(
        total_records=TOTAL_RECORDS,
        distinct_users=DISTINCT_USERS,
    )
    send_records_and_measure_shards(
        client=kinesis_client,
        stream_name=STREAM_NAME,
        records=telemetry_batch,
    )
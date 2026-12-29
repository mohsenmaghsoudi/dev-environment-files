"""Small PostgreSQL store for the local inventory exercise."""

import psycopg
from psycopg.rows import dict_row

DSN = "postgresql://shop:shop_local@127.0.0.1:55432/shop_fastapi"


def stock(quantity: int) -> str:
    match quantity:
        case 0:
            return "empty"
        case 1 | 2 | 3 | 4:
            return "low"
        case _:
            return "ready"


def query(sql: str, values: tuple = ()):
    with psycopg.connect(DSN, row_factory=dict_row) as db:
        return db.execute(sql, values).fetchone()


def save(item_id: int, name: str, quantity: int, create: bool):
    sql = "INSERT INTO inventory (id, name, quantity) VALUES (%s, %s, %s)"
    if create:
        sql += " ON CONFLICT (id) DO NOTHING"
    else:
        sql += " ON CONFLICT (id) DO UPDATE SET name=excluded.name, quantity=excluded.quantity"
    return query(sql + " RETURNING *", (item_id, name.strip(), quantity))


if __name__ == "__main__":
    print(query("SELECT current_database() AS database"))

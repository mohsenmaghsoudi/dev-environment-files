import os

from flask import Flask, request

from store import query, save, stock

app = Flask(__name__)


@app.get("/health")
def health():
    return {
        **query("SELECT current_database() AS database"),
        "label": os.getenv("SHOP_LABEL", "local"),
    }


@app.route("/items/<int(min=1,max=2147483647):item_id>", methods=["PUT", "POST"])
def write_item(item_id: int):
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return {"error": "Invalid JSON"}, 422
    name = data.get("name")
    quantity = data.get("quantity")
    if not isinstance(name, str) or not name.strip():
        return {"error": "Invalid name"}, 422
    if type(quantity) is not int or not 0 <= quantity <= 2147483647:
        return {"error": "Invalid quantity"}, 422
    label = stock(quantity)
    create = request.method == "POST"
    row = save(item_id, name, quantity, create)
    if row is None:
        return {"error": "Already exists"}, 409
    return {**row, "stock": label}, 201 if create else 200


@app.get("/items/<int(min=1,max=2147483647):item_id>")
def read_item(item_id: int):
    row = query("SELECT * FROM inventory WHERE id=%s", (item_id,))
    if row is None:
        return {"error": "Not found"}, 404
    return {**row, "stock": stock(row["quantity"])}


@app.delete("/items/<int(min=1,max=2147483647):item_id>")
def delete_item(item_id: int):
    query("DELETE FROM inventory WHERE id=%s RETURNING id", (item_id,))
    return "", 204

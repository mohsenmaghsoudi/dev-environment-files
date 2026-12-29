import os
from typing import Annotated

from fastapi import FastAPI, HTTPException, Path, Request, Response
from pydantic import BaseModel, Field

from store import query, save, stock

app = FastAPI(title="Inventory Lab")
ItemId = Annotated[int, Path(ge=1, le=2147483647)]


class Input(BaseModel):
    name: str = Field(pattern=r"\S")
    quantity: int = Field(strict=True, ge=0, le=2147483647)


@app.get("/health")
def health():
    return {
        **query("SELECT current_database() AS database"),
        "label": os.getenv("SHOP_LABEL", "local"),
    }


@app.post("/items/{item_id}", status_code=201)
@app.put("/items/{item_id}")
def write_item(item_id: ItemId, item: Input, request: Request):
    quantity = item.quantity
    label = stock(quantity)
    row = save(item_id, item.name, quantity, request.method == "POST")
    if row is None:
        raise HTTPException(409, "Already exists")
    return {**row, "stock": label}


@app.get("/items/{item_id}")
def read_item(item_id: ItemId):
    row = query("SELECT * FROM inventory WHERE id=%s", (item_id,))
    if row is None:
        raise HTTPException(404, "Not found")
    return {**row, "stock": stock(row["quantity"])}


@app.delete("/items/{item_id}")
def delete_item(item_id: ItemId):
    query("DELETE FROM inventory WHERE id=%s RETURNING id", (item_id,))
    return Response(status_code=204)

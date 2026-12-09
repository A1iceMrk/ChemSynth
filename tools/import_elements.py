import asyncio
import json
from pathlib import Path
import asyncpg

DATA_PATH = Path(__file__).resolve().parent.parent / "data" / "elements.json"
DB_DSN = "postgresql://postgres:Alice@localhost:5432/chemsynth"


async def import_data() -> None:
    with DATA_PATH.open("r", encoding="utf-8") as f:
        data = json.load(f)

    elements = data.get("elements", {})
    recipes = data.get("recipes", [])

    conn = await asyncpg.connect(DB_DSN)
    try:
        async with conn.transaction():
            # Очищаем рецепты перед перезаливкой, чтобы не плодить дубли при повторном запуске
            await conn.execute("DELETE FROM recipes;")

            for elem_id, info in elements.items():
                await conn.execute(
                    """
                    INSERT INTO elements (id, name, formula, description, starter)
                    VALUES ($1, $2, $3, $4, $5)
                    ON CONFLICT (id) DO UPDATE SET
                        name = EXCLUDED.name,
                        formula = EXCLUDED.formula,
                        description = EXCLUDED.description,
                        starter = EXCLUDED.starter;
                    """,
                    elem_id,
                    info.get("name", elem_id),
                    info.get("formula", ""),
                    info.get("desc", ""),
                    bool(info.get("starter", False)),
                )

            for recipe in recipes:
                first_id = recipe.get("first") or recipe.get("a")
                second_id = recipe.get("second") or recipe.get("b")
                result_id = recipe.get("result")
                if first_id and second_id and result_id:
                    await conn.execute(
                        """
                        INSERT INTO recipes (first_id, second_id, result_id)
                        VALUES ($1, $2, $3);
                        """,
                        first_id,
                        second_id,
                        result_id,
                    )

        print(f"Перенесено элементов: {len(elements)}, рецептов: {len(recipes)}")
    finally:
        await conn.close()


if __name__ == "__main__":
    asyncio.run(import_data())
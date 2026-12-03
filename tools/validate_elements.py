import json
from pathlib import Path

DATA_PATH = Path(__file__).resolve().parent.parent / "data" / "elements.json"


def validate_database(path: Path) -> None:
    if not path.exists():
        print(f"[ERROR] Файл базы не найден: {path}")
        return

    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)

    elements = data.get("elements", data) if isinstance(data, dict) else {}
    recipes = data.get("recipes", []) if isinstance(data, dict) else []

    print(f"Проверка файла: {path.name}")
    print(f"Всего элементов: {len(elements)}")

    errors = 0

    for elem_id, info in elements.items():
        if not isinstance(info, dict):
            print(f"[ERROR] Некорректная запись элемента: {elem_id}")
            errors += 1
            continue
        if not info.get("name"):
            print(f"[WARN] У элемента '{elem_id}' не заполнено поле 'name'")

    if isinstance(recipes, list):
        print(f"Всего рецептов: {len(recipes)}")
        for idx, recipe in enumerate(recipes, start=1):
            a = recipe.get("a") or recipe.get("first")
            b = recipe.get("b") or recipe.get("second")
            res = recipe.get("result")
            for key in (a, b, res):
                if key and key not in elements:
                    print(f"[ERROR] Рецепт #{idx}: неизвестный элемент '{key}'")
                    errors += 1

    if errors == 0:
        print("Проверка завершена успешно: ошибок не найдено.")
    else:
        print(f"Проверка завершена с ошибками: {errors}")


if __name__ == "__main__":
    validate_database(DATA_PATH)
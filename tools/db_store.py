import asyncio
import asyncpg

DB_DSN = "postgresql://postgres:Alice@localhost:5432/chemsynth"


class ChemSynthStore:
    """Асинхронный слой доступа к базе данных chemsynth."""

    def __init__(self, dsn: str = DB_DSN):
        self.dsn = dsn
        self._pool: asyncpg.Pool | None = None

    async def connect(self) -> None:
        """Создаёт пул подключений к PostgreSQL."""
        if self._pool is None:
            self._pool = await asyncpg.create_pool(self.dsn, min_size=1, max_size=5)

    async def close(self) -> None:
        """Закрывает пул подключений."""
        if self._pool is not None:
            await self._pool.close()
            self._pool = None

    async def get_elements(self) -> list[dict]:
        """Возвращает все элементы из таблицы elements."""
        async with self._pool.acquire() as conn:
            rows = await conn.fetch(
                "SELECT id, name, formula, description, starter FROM elements ORDER BY id"
            )
            return [dict(r) for r in rows]

    async def get_recipes(self) -> list[dict]:
        """Возвращает все рецепты синтеза из таблицы recipes."""
        async with self._pool.acquire() as conn:
            rows = await conn.fetch(
                "SELECT id, first_id, second_id, result_id FROM recipes ORDER BY id"
            )
            return [dict(r) for r in rows]

    async def get_progress(self) -> list[str]:
        """Возвращает список открытых игроком элементов."""
        async with self._pool.acquire() as conn:
            rows = await conn.fetch(
                "SELECT element_id FROM player_progress ORDER BY element_id"
            )
            return [r["element_id"] for r in rows]

    async def save_progress(self, element_ids: list[str]) -> None:
        """Сохраняет список открытых элементов в одной транзакции."""
        async with self._pool.acquire() as conn:
            async with conn.transaction():
                await conn.execute("DELETE FROM player_progress;")
                for elem_id in element_ids:
                    await conn.execute(
                        "INSERT INTO player_progress (element_id) VALUES ($1) ON CONFLICT DO NOTHING;",
                        elem_id,
                    )


async def _self_test() -> None:
    """Быстрая проверка работы с БД без запуска игры и сервера."""
    store = ChemSynthStore()
    await store.connect()
    try:
        elements = await store.get_elements()
        recipes = await store.get_recipes()
        progress = await store.get_progress()
        print(f"Элементов: {len(elements)}, рецептов: {len(recipes)}, в прогрессе: {len(progress)}")
        for item in elements[:5]:
            print(f"  - {item['id']}: {item['name']} ({item['formula']})")
    finally:
        await store.close()


if __name__ == "__main__":
    asyncio.run(_self_test())

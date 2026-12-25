# Universal C Makefile

Универсальный Makefile для проектов на C (C23) с автоматическим отслеживанием зависимостей, разделением сборок, синхронизацией ресурсов и простым подключением внешних библиотек.

## Возможности

- Автоматические зависимости: перекомпилируются только измененные .c и .h файлы (-MMD -MP).
- Рекурсивный поиск: находит все исходники в src/ любой вложенности без внешних утилит.
- Изоляция сборок: release и debug (с AddressSanitizer и UBSan) собираются в отдельные папки.
- Простое подключение библиотек: автоматическая настройка путей для статических (.a), динамических (.so) и header-only библиотек из deps/.
- Синхронизация ресурсов: папка assets/ автоматически копируется и обновляется рядом с бинарным файлом при сборке (если директория существует).
- Защита от ошибок: пересборка при изменении самого Makefile и проверка наличия исходников.

## Структура проекта

```text
project/
├── Makefile
├── .gitignore
├── src/
│   ├── main.c
│   └── module/
│       └── foo.c
├── include/
│   ├── header.h
│   └── module/
│       └── foo.h
├── assets/
│   └── sprite.png
├── deps/
│   ├── lib_a/
│   │   ├── include/
│   │   │   └── lib_a.h
│   │   └── lib/
│   │       └── liblib_a.a
│   ├── lib_b/
│   │   ├── include/
│   │   │   └── lib_b/
│   │   │       └── lib_b.h
│   │   └── lib/
│   │       └── liblib_b.so
│   ├── header_only_1/
│   │   └── single_header.h
│   └── header_only_2/
│       └── include/
│           └── header_only_2.h
└── build/
    ├── release/
    │   ├── app
    │   ├── assets/
    │   └── obj/
    └── debug/
        ├── app
        ├── assets/
        └── obj/
```

## Использование

```bash
# Релизная сборка (-O3)
make -j$(nproc)

# Отладочная сборка (-g3 -O0 + Sanitizers)
make BUILD=debug -j$(nproc)

# memory leak check
make valgrind

# compile debug and start gdb
make gdb

# docs 
make docs

# Собрать и запустить из папки сборки
make run

# Очистить артефакты сборки
make clean

# Показать текущие пути и флаги
make info

```

## Подключение библиотек

1. Поместите библиотеку в папку deps/<имя>/.
2. Добавьте <имя> в переменную LIBS_LIST в начале Makefile:

```makefile
LIBS_LIST := lib_a lib_b header_only_1 header_only_2
SYS_LIBS  := -lm
```

- Если в папке библиотеки есть поддиректория lib/, она подключится как скомпилированная (-L, -l и rpath).
- Если lib/ отсутствует, библиотека подключится как header-only (только пути к заголовочным файлам).

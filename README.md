# zapret-spotify-ipfinder*

Скрипт для Windows, который находит рабочие IP-адреса Spotify, проверяет их и автоматически обновляет файл `hosts`. Помогает обойти блокировки и ускорить доступ к Spotify.

# ⚠️ IMPORTANT NOTICE / ВАЖНОЕ УВЕДОМЛЕНИЕ

**English:**
Although this project is distributed under the Apache License 2.0, the author explicitly requests the following:
*   **NO COMMERCIAL SELLING**: You are strictly prohibited from selling this software, its code, or any services based on it.
*   **ATTRIBUTION IS REQUIRED**: You must give appropriate credit to the original author (**kroniksdwdwd**) and provide a link to this original repository (https://github.com/kroniksdwdwd/zapret-spotify-ipfinder). 
*   **NO COPYING AS YOUR OWN**: You may not claim this code as your own or create an exact copy of the interface without proper attribution or forking.
*   You are allowed to modify the code for personal use.

**Русский:**
Несмотря на то, что проект распространяется под лицензией Apache 2.0, автор настоятельно просит соблюдать следующие правила:
*   **ЗАПРЕТ НА ПРОДАЖУ**: Строго запрещено продавать данное программное обеспечение, его код или любые услуги на его основе.
*   **ОБЯЗАТЕЛЬНОЕ УКАЗАНИЕ АВТОРА**: Вы обязаны указать оригинального автора (**kroniksdwdwd**) и предоставить ссылку на этот репозиторий (https://github.com/kroniksdwdwd/zapret-spotify-ipfinder).
*   **НЕЛЬЗЯ ВЫДАВАТЬ ЗА СВОЁ**: Вы не можете выдавать этот код за свой собственный или делать точную копию интерфейса без указания авторства или без форка (создания ответвления).
*   Вам разрешено изменять код для личного использования.

---

## Что делает

- **Собирает IP** из `ips.txt` и из нескольких публичных списков
- **Фильтрует мусор** — оставляет только валидные IPv4, убирает локальные адреса и дубликаты
- **Проверяет каждый IP** все айдреса Spotify (spotify.com, scdn.co, api.spotify.com, open.spotify.com и т.д.)
- **Замеряет пинг** через TCP-подключение
- **Сортирует** рабочие IP: сначала те, что открывают больше доменов, затем с меньшим пингом
- **Пишет результаты** в `ips.txt` и `results.txt`
- **Обновляет hosts** — подменяет записи Spotify на выбранный IP и сбрасывает DNS-кэш
- **Делает бэкап** текущего hosts в `hosts.backup`

IP считается рабочим, если он успешно открывает **минимум 9 из 17** доменов Spotify.

## Требования

- Windows 10 или 11 (нужен `curl.exe`, встроен в систему)
- Права администратора (для записи в `hosts`)
- Доступ в интернет (для загрузки списков IP)

## Использование

**Двойной щелчок** по `check_spotify.bat` — скрипт сам запросит права администратора, найдёт IP, покажет меню выбора и обновит hosts.

**Только проверка** (без изменения hosts):
```cmd
check_spotify.bat check
```

## Файлы

| Файл | Назначение |
|------|-----------|
| `ips.txt` | Резервный список IP. Скрипт читает его и дописывает туда все рабочие адреса |
| `results.txt` | Отчёт: все проверенные IP, пинг, количество рабочих доменов |
| `hosts.backup` | Копия оригинального hosts перед изменением |
| `%TEMP%\spotify_ip\` | Временная папка, удаляется после завершения |

## Как это работает

1. Загружает IP из интернет-списков и `ips.txt`
2. Быстрая проверка: какие IP открывают `open.spotify.com` (код 200)
3. Полная проверка выживших по всем доменам
4. Сортировка: больше доменов → меньше пинг
5. Показывает меню, куда можно выбрать IP для hosts (по умолчанию — первый)
6. Записывает выбранный IP + все прошедшие домены в `hosts`
7. Сбрасывает DNS-кэш (`ipconfig /flushdns`)

## Важно

- Скрипт **не удаляет** ваши записи из `ips.txt` — только дополняет
- Перед изменением `hosts` создаётся резервная копия `hosts.backup`
- Если что-то пошло не так — восстановите hosts из бэкапа или удалите строки с `spotify.com`, `scdn.co`, `spotifycdn`
- После обновления hosts перезапустите Spotify, если он был открыт

*Copyright 2026 kroniksdwdwd

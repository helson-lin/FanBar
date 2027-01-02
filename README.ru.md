<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banners/fanbar-readme-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/banners/fanbar-readme-banner-light.png">
  <img src="docs/banners/fanbar-readme-banner-light.png" alt="FanBar — бесплатное нативное приложение с открытым кодом для управления вентиляторами macOS" width="100%">
</picture>

# FanBar — бесплатное управление вентиляторами Mac с открытым кодом

> Бесплатное приложение с открытым исходным кодом для управления вентиляторами Mac из строки меню. Следите за температурой и скоростью вентиляторов, задавайте фиксированные обороты или создавайте кривые охлаждения по температуре.

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ru.md"><strong>Русский</strong></a> ·
  <a href="README.fr.md">Français</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  <a href="https://getfanbar.com/?utm_source=github&utm_medium=referral&utm_campaign=readme"><strong>getfanbar.com</strong></a> ·
  <a href="https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme">Безопасен ли FanBar?</a> ·
  <a href="https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme">FanBar и Macs Fan Control</a>
</p>

<p align="center">
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="Лицензия: GPL-3.0">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases/latest">
    <img src="https://img.shields.io/github/v/release/helson-lin/FanBar?color=brightgreen" alt="release">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/github/downloads/helson-lin/FanBar/total?color=blue" alt="downloads">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fdmg-downloads.json" alt="Загрузки DMG" title="Суммарное число загрузок DMG по всем релизам, включая обновления; обновляется ежедневно.">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/stargazers">
    <img src="https://img.shields.io/github/stars/helson-lin/FanBar?color=yellow" alt="stars">
  </a><!--
  --><a href="#-поддержка-сертификата-apple">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fsigning-fund.json" alt="Поддержка сертификата Apple" title="Прогресс сборов на продление сертификата Apple Developer ($99/год); синхронизируется из ветки badges.">
  </a>
</p>

<p align="center">
  <a href="#-скриншоты">Скриншоты</a> •
  <a href="#-возможности">Возможности</a> •
  <a href="#️-загрузка">Загрузка</a> •
  <a href="#-использование">Использование</a> •
  <a href="#️-сборка-и-запуск">Сборка</a> •
  <a href="#️-архитектура">Архитектура</a> •
  <a href="#-непрерывная-интеграция-и-релизы">Релизы</a> •
  <a href="#-сообщить-о-проблеме">Проблемы</a> •
  <a href="#-поддержка-сертификата-apple">Поддержка</a>
</p>

</div>

FanBar работает на macOS 11 Big Sur и новее на совместимых Mac с Apple Silicon и Intel, которые отдают читаемые данные о вентиляторах через AppleSMC. В повседневной работе охлаждением безопасно и тихо управляет сама macOS, а ручное управление становится доступно только после одобрения подписанной службы управления.

## Коротко о FanBar

FanBar — бесплатное нативное приложение для строки меню macOS с открытым кодом. Оно показывает температуру CPU/GPU/SSD/аккумулятора и обороты вентиляторов. Обычное охлаждение остаётся под автоматическим управлением macOS, а ограниченное ручное управление включается только после того, как вы явно одобрите подписанный вспомогательный процесс (helper).

- **Поддерживаемые Mac:** macOS 11 Big Sur и новее на Mac с Apple Silicon и Intel, которые отдают читаемые данные о вентиляторах через AppleSMC.
- **Режимы охлаждения:** автоматический, фиксированные обороты, «Тихий», «Баланс», «Мощный» и «Максимум»; у каждого пресета своя редактируемая кривая «температура → обороты».
- **Границы безопасности:** целевые обороты не выходят за аппаратный диапазон каждого вентилятора, а FanBar пытается вернуть автоматическое управление, когда истекает время пресета, приложение завершается, соединение теряется или helper даёт сбой. Подробно о том, [что root-helper может и чего не может делать](https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Сравнение с Macs Fan Control:** см. [сравнение со ссылками на исходный код](https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Загрузка:** берите [последний нотаризованный релиз на GitHub](https://github.com/helson-lin/FanBar/releases/latest); аккаунт, подписка и реклама не нужны.
- **Данные о совместимости:** в [матрице устройств со ссылками на источники](https://getfanbar.com/compatibility?utm_source=github&utm_medium=referral&utm_campaign=readme) видно, что реально наблюдалось на конкретных Mac.

Официальный сайт публикует краткий [llms.txt](https://getfanbar.com/llms.txt?utm_source=github&utm_medium=referral&utm_campaign=readme) для поисковых систем и агентов, которым нужны достоверные сведения о продукте.


## 📸 Скриншоты

Русский интерфейс в светлом и тёмном оформлении. Язык можно переключить на английский, упрощённый или традиционный китайский, японский, французский, корейский или немецкий в разделе **Настройки → Основные → Язык интерфейса** без перезапуска.

<table>
  <tr>
    <th>Светлое</th>
    <th>Тёмное</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-light-ru.png" alt="Панель FanBar в строке меню на русском (Светлое)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dark-ru.png" alt="Панель FanBar в строке меню на русском (Тёмное)" width="100%"></td>
  </tr>
</table>

На Mac с двумя вентиляторами панель показывает их рядом, у каждого своя скорость, состояние и диапазон. Снимок сделан на MacBook Pro (M2 Max) в профиле «Баланс».

<table>
  <tr>
    <th>Светлое</th>
    <th>Тёмное</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-light-ru.png" alt="Панель FanBar в строке меню на русском, MacBook Pro с двумя вентиляторами (Светлое)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-dark-ru.png" alt="Панель FanBar в строке меню на русском, MacBook Pro с двумя вентиляторами (Тёмное)" width="100%"></td>
  </tr>
</table>

В разделе «Охлаждение» у каждого пресета панели своя редактируемая кривая «температура → обороты».

<table>
  <tr>
    <th>Светлое</th>
    <th>Тёмное</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-cooling-light-ru.png" alt="Настройки охлаждения FanBar на русском (Светлое)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-cooling-dark-ru.png" alt="Настройки охлаждения FanBar на русском (Тёмное)" width="100%"></td>
  </tr>
</table>

В разделе «Оформление» выбирается значок в строке меню и то, что он показывает, с живым предпросмотром в имитации строки меню.

<table>
  <tr>
    <th>Светлое</th>
    <th>Тёмное</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-appearance-light-ru.png" alt="Настройки оформления FanBar на русском (Светлое)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-appearance-dark-ru.png" alt="Настройки оформления FanBar на русском (Тёмное)" width="100%"></td>
  </tr>
</table>

Раздел «Основные» включает локальную проверку совместимости, состояние службы управления, автовозврат, уведомления, язык, запуск при входе, обновления, а также инструмент командной строки и Raycast. Раздел «Журнал» записывает температуры и обороты вентиляторов в CSV. Длинные страницы настроек прокручиваются.

<table>
  <tr>
    <th>Светлое</th>
    <th>Тёмное</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-general-light-ru.png" alt="Основные настройки FanBar на русском (Светлое)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-general-dark-ru.png" alt="Основные настройки FanBar на русском (Тёмное)" width="100%"></td>
  </tr>
</table>

## ✨ Возможности

- **Состояние с одного взгляда** — значок в строке меню, температура CPU, средние обороты вентиляторов или всё вместе — в строку или друг над другом, чтобы сэкономить место.
- **Значки строки меню** — «Вихрь», «Кольцо», «Жирный», «Пропеллер», «Вентилятор», «Защита», «Контур» или «Нет», чтобы скрыть значок и показать только показание. Нарисованные значки оптически согласованы с системными, а ступица закрашивается, пока FanBar управляет вентиляторами. Нарисованный значок вращается вместе с вентиляторами и плавно останавливается, когда они замирают; отключите это в **Настройки → Оформление**, чтобы значок не двигался и экономил немного CPU.
- **Виджет на рабочем столе** — в macOS 14 и новее добавьте FanBar на рабочий стол, чтобы видеть средние обороты, скорость каждого вентилятора, температуру CPU и режим управления. Обновлением виджетов управляет WidgetKit по системному расписанию, а не каждую секунду.
- **Живая визуализация** — у каждого вентилятора на первом месте обороты и диапазон скорости на шкале от 0 до максимума. Компактная сетка показывает загрузку CPU, GPU, памяти и диска цветом по уровню (зелёный, оранжевый, красный); диск оценивается по свободному месту. Температура CPU/GPU, а также SSD и аккумулятора, если Mac их отдаёт, с графиком за последние десять минут.
- **Несколько режимов охлаждения** — верните автоматическое управление macOS, задайте целевые обороты или выберите пресет «Тихий», «Баланс», «Мощный» или «Максимум».
- **Умные температурные кривые** — у каждого пресета панели своя редактируемая кривая, плавно меняющая мощность вентиляторов в зависимости от температуры чипа.
- **Выбор источника температуры** — управляйте кривой по температуре CPU, GPU или SSD; при недоступности датчика срабатывает безопасный резервный механизм.
- **Оповещения о высокой температуре** — по желанию включите уведомления macOS, когда CPU или GPU достигает заданного порога (60–105 °C / 140–221 °F, по умолчанию 90 °C / 194 °F); каждый эпизод перегрева вызывает одно оповещение, которое снова активируется после остывания. Выбранный звук оповещения воспроизводится, даже если звуки уведомлений выключены или включён режим фокусирования. При перегреве панель предлагает одним нажатием включить максимальное охлаждение.
- **Командная строка и Raycast** — инструмент `fanbar` показывает состояние и температуры, переключает пресеты, задаёт фиксированные обороты или возвращает вентиляторы macOS из Терминала или скриптов; вывод `--json` подходит для автоматизации. Установите его в **Настройки → Основные → Командная строка и автоматизация**; там же настраиваются Script Commands для Raycast.
- **Журнал CSV** — каждые 2–60 секунд записывает температуры CPU, GPU, SSD и аккумулятора, обороты вентиляторов и режим управления в CSV-файлы в `~/Library/Application Support/FanBar/Logs`; новый файл начинается при запуске, в полночь или никогда.
- **Безопасный откат** — целевые обороты ограничены аппаратным диапазоном каждого вентилятора. При выходе, разрыве соединения или сбое службы FanBar пытается вернуть автоматическое управление macOS.
- **Нативная авторизация** — при первом запуске FanBar объясняет, зачем нужна служба управления, и открывает нужную страницу настроек macOS.
- **Восемь языков** — English, 简体中文, 繁體中文 (общий или тайваньский), 日本語, Русский, Français, 한국어 и Deutsch, либо язык системы.
- **Единица температуры (°C / °F)** — автоматически следует системным настройкам macOS или задаётся вручную (Цельсий или Фаренгейт) в **Настройки → Основные** с мгновенным обновлением в строке меню, панели, графиках, редакторе кривой, уведомлениях, виджете и CLI.

## ⬇️ Загрузка

Последняя нотаризованная сборка доступна на странице [GitHub Releases](https://github.com/helson-lin/FanBar/releases/latest):

| Чип | Файл |
|:--|:--|
| Apple Silicon | `FanBar-<version>-arm64.dmg` |
| Intel | `FanBar-<version>-x86_64.dmg` |
| Универсальный (используется обновлениями Sparkle на Intel) | `FanBar-<version>.dmg` |

### Установка через Homebrew

Если у вас установлен [Homebrew](https://brew.sh), выполните:

```sh
brew install --cask fanbar
```

Cask устанавливает подписанное и нотаризованное универсальное приложение для Apple Silicon и Intel в `/Applications`. Запустите FanBar и одобрите службу управления, чтобы включить управление вентиляторами. Если FanBar уже установлен вручную, завершите его и переместите `/Applications/FanBar.app` в Корзину перед установкой через Homebrew.

FanBar умеет обновляться сам через Sparkle. Чтобы обновить его явно через Homebrew:

```sh
brew update
brew upgrade --cask fanbar
```

Чтобы удалить, сначала завершите FanBar, затем выполните:

```sh
brew uninstall --cask fanbar
```

Добавьте `--zap`, чтобы также удалить сохранённые настройки и кэши. Homebrew может запросить пароль администратора, чтобы выгрузить службу управления вентиляторами.

### Требования

- macOS 11 Big Sur или новее
- Mac, отдающий данные о вентиляторах через AppleSMC
- Xcode 26 и Swift 6 для локальной сборки

> [!WARNING]
> AppleSMC — недокументированный аппаратный интерфейс. Снижение скорости вентиляторов может повысить температуру; длительная работа на высоких оборотах увеличивает шум, энергопотребление и механический износ. Используйте ручное управление, только понимая эти компромиссы, а в обычной работе предпочитайте автоматический режим или умное охлаждение.

## 🚀 Использование

1. Запустите FanBar — текущая температура и скорость вентиляторов появятся в строке меню.
2. Чтобы управлять вентиляторами, выберите **Включить управление вентиляторами** и следуйте запросу авторизации macOS.
3. Выберите пресет панели или фиксированные обороты во всплывающей панели. Пункт **Авто** в любой момент возвращает управление macOS.

Фиксированные обороты и пресеты панели могут вернуть управление macOS через 15 минут, 30 минут или час.

В macOS 14 и новее откройте редактор виджетов Центра уведомлений и добавьте **FanBar**. Виджет показывает последний снимок данных из основного приложения; частотой обновления управляет WidgetKit, поэтому для посекундных показаний используйте панель в строке меню.

### Командная строка и Raycast

В **Настройки → Основные → Командная строка и автоматизация → Инструмент командной строки** нажмите **Установить…**. FanBar создаст ссылку `/usr/local/bin/fanbar` на инструмент внутри приложения, поэтому он обновляется вместе с FanBar.

```sh
fanbar status                  # режим, пресет, вентиляторы, температуры
fanbar preset set performance
fanbar mode fixed 3000 --hold  # держать, пока не измените
fanbar mode auto               # вернуть вентиляторы macOS
```

Если FanBar не может подтвердить, кто управляет вентиляторами, команды `status` и `temps` завершаются с кодом 1. Откройте панель или повторите возврат управления командой `fanbar mode auto`.

Без `--hold` управление вернётся к macOS по таймеру автовозврата из настроек. С `--json` вывод становится машиночитаемым. Если FanBar не запущен, команда откроет его в фоне; для смены режима нужна одобренная служба управления.

Для Raycast установите [расширение FanBar](https://www.raycast.com/JarinHe/fanbar) из Raycast Store. Оно переключает пресеты (включая собственные), задаёт фиксированные обороты, возвращает автоматический режим, показывает состояние вентиляторов и может держать температуру CPU в строке меню. Нужен инструмент `fanbar`, описанный выше.

Если вместо расширения нужны Script Commands, нажмите **Настроить в Raycast…** в том же разделе, затем один раз добавьте папку скриптов в Raycast (Settings → Extensions → **+** → Add Script Directory). После этого в Raycast можно переключать пресеты, задавать фиксированные обороты, возвращать автоматический режим и видеть температуры CPU, GPU и SSD в корневом поиске.

Полное описание: [docs/cli.md](docs/cli.md) (на английском).

### Смена языка интерфейса

Откройте **Настройки → Основные → Язык интерфейса** и выберите:

- **System** — язык, текущий на Mac (упрощённый или традиционный китайский, японский, русский, французский, корейский, немецкий; иначе английский)
- **English**
- **简体中文**
- **繁體中文**
- **繁體中文（台灣）**
- **日本語**
- **Русский**
- **Français**
- **한국어**
- **Deutsch**

Настройка действует для панели в строке меню, окна настроек, вводного руководства, сообщений о состоянии, ошибок службы управления и виджета на рабочем столе.

## 📊 Статистика использования

FanBar проверяет обновления через `update.getfanbar.com`: сервис перенаправляет на appcast в GitHub и анонимно считает проверки. По умолчанию считается только число проверок в день по версиям приложения. Если вы включите передачу (по умолчанию выключена, вопрос задаётся один раз), FanBar раз в неделю также отправляет неделю установки, модель Mac, основную версию macOS, архитектуру чипа и страну, определённую Cloudflare по запросу. IP-адрес, идентификатор устройства, серийный номер и названия приложений не сохраняются, а группы меньше 5 не публикуются; сводные данные доступны на [getfanbar.com/stats](https://getfanbar.com/stats). Передачу можно отключить в любой момент в настройках, под пунктом автоматических обновлений; отключение автоматической проверки обновлений также останавливает автоматический подсчёт. Подробности: [PRIVACY.md](services/update/PRIVACY.md).

## 🤝 Сообщество

[Участие в разработке](CONTRIBUTING.md) · [Кодекс поведения](CODE_OF_CONDUCT.md) · [Поддержка](SUPPORT.md) · [Политика безопасности](SECURITY.md)

О предполагаемых уязвимостях сообщайте через закрытый канал, указанный в политике безопасности. Для ошибок, предложений и вопросов по использованию есть публичные формы ниже.

## 🐛 Сообщить о проблеме

Перед отправкой поищите среди [существующих обращений](https://github.com/helson-lin/FanBar/issues). Затем [выберите форму](https://github.com/helson-lin/FanBar/issues/new/choose) для ошибки, предложения или вопроса. В отчёте об ошибке укажите версию FanBar, версию macOS, модель Mac и шаги воспроизведения. Пожалуйста, удаляйте личные данные со скриншотов и из журналов.

## 🛠️ Сборка и запуск

Клонируйте репозиторий и соберите локальный пакет приложения:

```sh
zsh scripts/generate-icons.sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
open dist/FanBar.app
```

`FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=-` создаёт ad-hoc пакет только для проверки сборки. Его привилегированный helper не сможет пройти аутентификацию, поэтому для проверки управления вентиляторами или распространения используйте настоящий сертификат подписи. Настройка окружения и проверки описаны в [CONTRIBUTING.md](CONTRIBUTING.md).

### Создание локального DMG

```sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/build-dmg.sh
```

По умолчанию результат — `dist/FanBar-<version>.dmg`. Чтобы собрать под конкретную архитектуру:

```sh
FANBAR_ARCHS=arm64 FANBAR_APP_OUTPUT=dist/FanBar-arm64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-arm64.dmg zsh scripts/build-dmg.sh dist/FanBar-arm64.app

FANBAR_ARCHS=x86_64 FANBAR_APP_OUTPUT=dist/FanBar-x86_64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-x86_64.dmg zsh scripts/build-dmg.sh dist/FanBar-x86_64.app
```

Проверить подпись, архитектуру и структуру установки DMG:

```sh
zsh scripts/test-dmg.sh dist/FanBar-0.6.3.dmg
```

## 🏗️ Архитектура

FanBar отделяет интерфейс от привилегированной записи:

```text
FanBar.app → привилегированный XPC → FanBarHelper (root) → AppleSMC
```

Helper не позволяет записывать произвольные ключи SMC. Он умеет только читать вентиляторы, задавать ограниченные целевые обороты, пресет или долю охлаждения и возвращать автоматическое управление. В macOS 13 и новее используется `SMAppService`; в macOS 11–12 — совместимая регистрация через launchd.

## 📦 Непрерывная интеграция и релизы

Pull request должен пройти lint, проверку форматирования, сборку без предупреждений, тесты и покрытие изменений; см. [docs/code-quality.md](docs/code-quality.md).

FanBar использует Sparkle 2 для онлайн-обновлений. Стабильная лента — ресурс `appcast.xml` в последнем релизе на GitHub. Каждое обновление должно пройти проверку Developer ID, нотаризации и независимой подписи EdDSA FanBar.

Один раз сохраните учётные данные нотаризации Apple на Mac, с которого выпускаются релизы:

```sh
xcrun notarytool store-credentials FanBar-notary \
  --apple-id "your Apple ID" \
  --team-id "64S5F787T9"
```

После коммита обновлённого `CFBundleShortVersionString` и увеличенного `CFBundleVersion` в `main` опубликуйте релиз локально:

```sh
gh auth login -h github.com
FANBAR_NOTARY_PROFILE=FanBar-notary zsh scripts/release-local.sh
```

Локальная команда релиза требует чистого checkout `main` и выполняет сборку universal2, а также отдельных DMG для `arm64` и `x86_64`, подпись, нотаризацию, проверку DMG, контрольные суммы, подписанный appcast, Git-тег и загрузку релиза на GitHub. Существующие релизы по умолчанию не перезаписываются; `--replace-assets` используйте только для намеренного повтора.

Закрытый ключ Sparkle хранится в связке ключей входа под учётной записью `FanBar`. Не генерируйте его заново после первого релиза: установленные клиенты должны продолжать доверять тому же открытому ключу. Для релизов из CI также нужен экспортированный закрытый ключ в секрете GitHub Actions `SPARKLE_PRIVATE_KEY`.

GitHub Actions проверяет сборки universal2 при push и в pull request. По умолчанию релизы публикуются локально. Чтобы включить публикацию из CI по тегу, задайте переменную репозитория `FANBAR_PUBLISH_FROM_CI=true` и настройте `SPARKLE_PRIVATE_KEY` и остальные секреты релиза. Не включайте публикацию из CI, если пользуетесь локальной командой релиза.

Когда публикация из CI включена, отправьте тег, соответствующий версии приложения:

```sh
git tag -a v0.6.3 -m "FanBar 0.6.3"
git push origin v0.6.3
```

### Обновление Homebrew cask

Когда CI публикует релиз, задача `homebrew` в `macos-release.yml` закрепляет cask на этой версии и открывает PR `chore/homebrew-cask-<version>`; слейте его после прохождения проверок. После локальной публикации или чтобы закрепить другой тег, запустите скрипт и отправьте изменение cask в PR сами:

```sh
python3 scripts/update-homebrew-cask.py          # Последний стабильный релиз
# Или: python3 scripts/update-homebrew-cask.py v0.6.3
```

Скрипту нужны Python 3 и авторизованный `gh` CLI. Он отклоняет черновики, предварительные релизы и релизы без универсального DMG. Слейте `Casks/fanbar.rb` в `main`, чтобы новая версия стала доступна через `brew update`. Workflow Homebrew в CI проверяет стиль cask, контрольную сумму загрузки, установку и удаление.

## ⭐ История звёзд

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=helson-lin/FanBar&type=Date)](https://star-history.com/#helson-lin/FanBar&Date)

</div>

## 💛 Поддержка сертификата Apple

FanBar бесплатен и открыт — без аккаунтов, подписок и рекламы. Однако официальные подписанные и нотаризованные сборки, а также проверка подлинности привилегированного хелпера для управления вентиляторами требуют участия в Apple Developer Program ($99/год).

<div align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ru-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ru-light.svg">
      <img src="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-ru-light.svg" alt="Прогресс сборов на сертификат подписи Apple Developer" width="680">
    </picture>
  </a>
</div>

<p align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1"><strong>Поддержать продление сертификата Apple →</strong></a>
</p>

<sub>Поддержка полностью добровольна — FanBar в любом случае остаётся бесплатным и с открытым исходным кодом. В прогрессе учитываются чистые поступления (после удержания платёжных комиссий), которые идут исключительно на сертификат Apple Developer ($99/год); излишек переносится на последующие годы продления. Данные и карточки синхронизируются из ветки <a href="https://github.com/helson-lin/FanBar/tree/badges"><code>badges</code></a>.</sub>

**Спасибо поддержавшим проект:** Aiden Wong, Jeffrey Schumann, zhengyafan

## 🧩 Другие приложения автора

- **[Framecho](https://getframecho.com/?utm_source=github&utm_medium=referral&utm_campaign=fanbar_readme)** — Нативное приложение для macOS для скриншотов, записи экрана и монтажа видео. Локальное хранение, базовые функции бесплатны.

## 🙏 Благодарности и лицензия

Copyright © 2024–2026 Jarin He. Исходный код FanBar распространяется по лицензии [GNU General Public License v3.0](LICENSE).

Вы можете использовать, изменять и распространять FanBar, в том числе в коммерческих целях, соблюдая GPL-3.0: сохраняйте уведомления об авторских правах и лицензии и публикуйте исходный код любой распространяемой изменённой версии под той же лицензией.

**Название и значок не входят в лицензию.** Название «FanBar» и значок/логотип FanBar не подпадают под GPL-3.0. Распространяя изменённую версию, вы должны переименовать её и заменить значок, чтобы её нельзя было спутать с официальным FanBar.

**Нет связи с «FanBar Pro».** Недавно кто-то выпустил продукт «FanBar Pro». Он не имеет отношения к этому проекту и его автору (Jarin He); я его не одобрял, не санкционировал и не проверял. Единственный официальный источник — этот репозиторий и его [Releases](https://github.com/helson-lin/FanBar/releases). Любые другие загрузки — на ваш риск.

Последовательность управления для Apple Silicon опирается на проект [`agoodkind/macos-smc-fan`](https://github.com/agoodkind/macos-smc-fan) под лицензией MIT. Полный список сторонних компонентов — в [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Спасибо всем, кто сообщал об ошибках и помогал улучшить FanBar:

<table>
  <tr>
    <td align="center">
      <img src="docs/contributors/qingcang.png" width="64" height="64" alt="Аватар 倾藏"><br>
      <sub><b>倾藏</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/yisasayisa.png" width="64" height="64" alt="Аватар 一撒撒一撒"><br>
      <sub><b>一撒撒一撒</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/taolela.png" width="64" height="64" alt="Аватар Taolela"><br>
      <sub><b>Taolela</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/estelle00.png" width="64" height="64" alt="Аватар Estelle00"><br>
      <sub><b>Estelle00</b></sub>
    </td>
  </tr>
</table>

### Локальная проверка совместимости

Откройте **Настройки → Основные → Совместимость устройства**, чтобы проверить отдельные датчики температуры, показания вентиляторов и состояние службы управления и запросов. Вводное руководство и предупреждения раздела «Охлаждение» ведут туда же.

Проверки остаются на этом Mac: они не обращаются к серверу, не устанавливают службу и не меняют скорость вентиляторов. Отсутствие показаний или неудачные попытки не означают несовместимость. Готовность службы и принятые запросы не подтверждают фактические обороты; сведения о запросах хранятся только в течение сеанса.

Встроенный каталог сопоставляет модель и версии ОС, приложения и helper локально. Сейчас в нём нет формально проверенных записей, о чём сказано явно. Отчёты можно просмотреть и сохранить в JSON офлайн. Необязательная отправка на https://report.getfanbar.com требует явного согласия; исходные отчёты остаются закрытыми, если пользователь не выберет публикацию после проверки. Независимые ключи отзыва сохраняются в Связке ключей этого Mac до отправки. Закрытая схема отчёта исключает серийные номера, уникальные идентификаторы устройства, пользователей, пути, процессы и историю температур.

Сервис с открытым кодом на Workers + D1, публичная матрица, интерфейс проверки, схема загрузки и правила обработки находятся в [services/compatibility](services/compatibility/README.md) и [contracts](contracts).

## 👥 Участники

Спасибо всем, кто внёс вклад в код, исправления и переводы FanBar:

<!-- CONTRIBUTORS:START -->
<table>
  <tr>
    <td align="center">
      <a href="https://github.com/helson-lin">
        <img src="https://avatars.githubusercontent.com/u/84565447?v=4&amp;s=128" width="64" height="64" alt="helson-lin"><br>
        <sub><b>helson-lin</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/pincetgore">
        <img src="https://avatars.githubusercontent.com/u/24554759?v=4&amp;s=128" width="64" height="64" alt="pincetgore"><br>
        <sub><b>pincetgore</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/anaveto">
        <img src="https://avatars.githubusercontent.com/u/30415728?v=4&amp;s=128" width="64" height="64" alt="anaveto"><br>
        <sub><b>anaveto</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mixsad">
        <img src="https://avatars.githubusercontent.com/u/41942771?v=4&amp;s=128" width="64" height="64" alt="mixsad"><br>
        <sub><b>mixsad</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/DingWeizhe">
        <img src="https://avatars.githubusercontent.com/u/6461899?v=4&amp;s=128" width="64" height="64" alt="DingWeizhe"><br>
        <sub><b>DingWeizhe</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/duc-mt">
        <img src="https://avatars.githubusercontent.com/u/88569156?v=4&amp;s=128" width="64" height="64" alt="duc-mt"><br>
        <sub><b>duc-mt</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/Hisn00w">
        <img src="https://avatars.githubusercontent.com/u/212549348?v=4&amp;s=128" width="64" height="64" alt="Hisn00w"><br>
        <sub><b>Hisn00w</b></sub>
      </a>
    </td>
  </tr>
  <tr>
    <td align="center">
      <a href="https://github.com/ivLis-Studio">
        <img src="https://avatars.githubusercontent.com/u/25863234?v=4&amp;s=128" width="64" height="64" alt="ivLis-Studio"><br>
        <sub><b>ivLis-Studio</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mliemm">
        <img src="https://avatars.githubusercontent.com/u/57231635?v=4&amp;s=128" width="64" height="64" alt="mliemm"><br>
        <sub><b>mliemm</b></sub>
      </a>
    </td>
  </tr>
</table>
<!-- CONTRIBUTORS:END -->

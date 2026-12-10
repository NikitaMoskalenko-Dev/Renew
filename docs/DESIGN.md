# 01 · Renew — дизайн-система в Figma

Файл: https://www.figma.com/design/AbtRpt1Igd4ItDiHL504fG (Renew — Design, страница «Components»).

## Переменные

| Коллекция | Содержимое |
|-----------|-----------|
| Primitives | 35 цветов: gray, indigo (акцент), red, green, orange, blue, pink, purple, teal |
| Color | 26 семантических цветов, светлая тема: `bg/*`, `text/*`, `border/default`, `accent/*`, `danger/*`, `success/*`, `warning/*`, `category/*` |
| Color Dark | те же 26 имён, значения тёмной темы |
| Spacing | 2xs 2, xs 4, sm 8, md 12, lg 16, xl 20, 2xl 24, 3xl 32, 4xl 40 |
| Radius | sm 8, md 12, lg 16, xl 24, full 999 |

Тёмная тема лежит в отдельной коллекции, потому что бесплатный тариф Figma допускает один режим на коллекцию. На платном тарифе значения из `Color Dark` переносятся вторым режимом в `Color`.

Для iOS у цветов задан code syntax вида `Color.renew.bgScreen`.

## Текстовые стили

12 стилей `iOS/*` на шрифте **Inter** (Large Title, Title 1–3, Headline, Body, Callout, Subhead, Subhead Semibold, Footnote, Caption, Amount Display). В приложении используется системный SF Pro. В Figma он не подошёл: в среде, где работает плагин, SF Pro не измеряется и текст не рисуется.

## Компоненты

| Компонент | Варианты и свойства |
|-----------|--------------------|
| Button | Style: Primary / Secondary / Destructive / Text × State: Default / Disabled, свойство Label |
| Chip | Selected: False / True, свойство Label |
| Section Header | свойства Title, Action, Show action |
| Summary Card | свойства Label, Amount, Subtitle |
| Member Row | свойства Name, Meta, Amount, Initial, Kid (boolean) |
| Subscription Row | Category (Video, Music, Cloud, Software, Games, News, Fitness, Other) × Due (Normal / Soon), свойства Name, Meta, Amount, Due text, Initial |
| Tab Bar | Selected: Subscriptions / Totals / Calendar / Groups |
| Import Row | Status: Selected / Unselected / Review, свойства Name, Meta, Amount |

## Расхождение с кодом

Компонент **Tab Bar** в Figma изображает обычный нижний бар из 4 вкладок. В коде теперь кастомный таб-бар с плавающей кнопкой «+» над ним (круг 56 pt справа, зазор 16 pt) и боковым меню (см. [SCREENS.md](SCREENS.md), раздел 13). В Figma этих двух элементов пока нет. Когда вернётся доступ к Figma MCP, нужно добавить компоненты «Tab Bar + FAB» и «Sidebar» и перерисовать экраны.

## Статус экранов

Экраны «Подписки» и «Итоги» были написаны, но не созданы: на бесплатном тарифе Figma закончился лимит вызовов MCP. Подтверждение импорта и лист добавления не начаты. Скрипт построения экранов нужно запустить заново, когда лимит сбросится или тариф будет повышен.

Все цвета, отступы и радиусы в компонентах привязаны к переменным.

## Дальше

Собрать экраны из [SCREENS.md](SCREENS.md) на этих компонентах, начиная с подтверждения импорта.

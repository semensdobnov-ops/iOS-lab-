# iOS Lab

Локальное iOS-приложение для просмотра сведений об устройстве, импорта plist и ведения исследовательского журнала.

## Облачная сборка
GitHub Actions запускается вручную: Actions → Build iOS Lab IPA → Run workflow. Промежуточные коммиты не создают новые IPA.

## Установка
Workflow создаёт неподписанный IPA. Перед установкой на iPhone его необходимо подписать собственным сертификатом/Apple ID через совместимый sideloading-инструмент. Не загружайте сертификаты и пароли в этот репозиторий.

## Ограничения
Обычное приложение iOS работает в sandbox и не может читать kernelcache или защищённый системный MobileGestalt. Plist Editor supports editing nested dictionaries and arrays, changing strings, numbers and booleans, and exporting an edited copy without overwriting the original. Проверка полноценной сборки и установки на iOS 18.7.8 ещё требуется.


## Version 0.5 — interface and plist editor milestone

- Universal iPhone and iPad target.
- Expandable/collapsible plist dictionaries and arrays.
- Search through plist keys, values, paths and data types.
- The editor for a selected value appears directly below that row.
- Full-size responsive content and background extending through safe areas.
- XML and binary plist import with separate-copy export; the source file is not overwritten.

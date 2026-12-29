# iOS Lab

Локальное iOS-приложение для просмотра сведений об устройстве, импорта plist и ведения исследовательского журнала.

## Облачная сборка
GitHub Actions запускается при push в main или вручную через Actions → Build iOS Lab IPA → Run workflow.

## Установка
Workflow создаёт неподписанный IPA. Перед установкой на iPhone его необходимо подписать собственным сертификатом/Apple ID через совместимый sideloading-инструмент. Не загружайте сертификаты и пароли в этот репозиторий.

## Ограничения
Обычное приложение iOS работает в sandbox и не может читать kernelcache или защищённый системный MobileGestalt. Plist Editor supports editing nested dictionaries and arrays, changing strings, numbers and booleans, and exporting an edited copy without overwriting the original. Проверка полноценной сборки и установки на iOS 18.7.8 ещё требуется.


## Version 0.4

- Hardware model identification for iPhone12,8.
- Editable nested property-list dictionaries and arrays with separate export.

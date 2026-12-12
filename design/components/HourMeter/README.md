Carte du compteur d'heures d'un moteur : valeur courante, prochaine échéance en heures et progression vers elle.

La valeur (`data-lg`) est la dernière lecture de `HourMeterReading`. La barre montre la part de l'intervalle écoulée depuis la dernière intervention, entre 0 et 100 %. Le bouton « Relever les heures » ouvre la saisie d'un relevé ; il est l'action principale de la carte.

Un bateau à deux moteurs affiche une carte par moteur, titrée « Moteur bâbord » / « Moteur tribord » d'après `Equipment#side`.

Rails : `Gb::HourMeterComponent.new(equipment: engine)`.
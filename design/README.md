# Instrument de bord

Le design system de GMAO Plaisance, la GMAO pour plaisanciers : sobre et dense comme un instrument de navigation, pensé mobile d'abord, avec un mode sombre pour consulter à bord de nuit. Le bleu est celui de rado2loc (marine `#0b3b6a` en clair, bleu ciel `#8cc0f0` en sombre) ; les fonds nuit en viennent aussi.

## Principes

- **L'information d'abord.** L'accueil répond en un coup d'œil à trois questions : qu'est-ce qui est en retard, qu'est-ce qui arrive, où en sont les heures moteur.
- **Sobre.** Un bleu, trois couleurs d'état, rien d'autre. Pas d'ombres : une bordure `line` suffit.
- **Les chiffres sont des instruments.** Nombres, heures et dates en JetBrains Mono, en gras, pour qu'on les lise de loin.
- **Mobile d'abord.** Toute cible cliquable fait 44 px minimum (`touch-min`) ; l'action « + Intervention » reste à portée de pouce.
- **Le statut ne dépend jamais de la couleur seule.** Chaque état porte un mot (« En retard · 6 j »).

## Ton et rédaction

- Phrases courtes, vocabulaire de plaisancier : ponton, gréement, hivernage, anodes, heures moteur.
- Boutons à l'infinitif ou à l'impératif : « Relever les heures », « Enregistrer l'intervention ».
- Majuscule seulement en début de phrase, y compris dans les titres. Pas d'emoji.
- Unités écrites en toutes lettres ou avec leur symbole exact : « 1 248 h », « tous les 200 h », « 12 mois ».
- Erreur : ce qui ne va pas, puis quoi faire. « Heures inférieures au dernier relevé (1 248 h) : saisissez une valeur plus élevée. »

## Couleur

- Fond de page `surface`, cartes `surface-raised`, filets `line`, rails de progression `track`.
- Texte `ink` ; métadonnées `ink-muted`.
- `primary` pour le bouton principal, les liens, la progression et l'onglet actif. Un seul bouton principal par écran.
- États de tâche : `danger` (en retard), `warning` (échéance proche), `neutral` (à venir), `success` (fait), chacun avec son `-soft` en fond. Ils ne s'emploient que pour un statut.
- `marine-fill` pour les grands aplats (couverture, bandeaux) ; texte dessus : `on-marine-fill`.
- Toutes les paires texte/fond documentées dépassent 4,5:1 dans les deux thèmes ; `line-strong` et `focus` dépassent 3:1.

## Mode sombre

- Le thème Nuit est livré avec la V1. Fond `surface` `#06182b` (mer de nuit), cartes `#0d2440`.
- En sombre, `primary` s'éclaircit en bleu ciel et le texte du bouton devient `on-primary` foncé.
- Les teintes d'état s'éclaircissent (rouge saumon, jaune) sur des fonds sombres teintés : pas d'éblouissement de nuit.
- Le thème suit `prefers-color-scheme` par défaut ; l'utilisateur peut le forcer dans ses préférences.

## Typographie

- Inter pour les titres et le texte, JetBrains Mono pour les données. Deux familles, rien d'autre.
- Titres en 700 (`title-lg` 26 px, `title-md` 18 px) ; texte en 400 à 600 (`body` 15 px, `body-sm` 13 px, `label` 14 px, `caption` 12 px).
- Données en gras : `data-xl` (28 px) pour les compteurs, `data-lg` (26 px) pour les heures moteur, `data` (14 px) pour les valeurs courantes.

## Espacement et formes

- Échelle de 4 px (`space-1` à `space-8`). Gouttière latérale d'un écran mobile : `space-5` (20 px). Écart entre blocs : `space-6`.
- Rayons : `radius-md` (8 px) pour tout ce qui est une carte, un bouton ou une tuile ; `radius-pill` pour les badges et le bouton rond ; `radius-xs` (4 px) pour le rail de progression.
- Cadre de référence : écran de 390 × 844 px.

## Icônes

- Au trait, 2 px, bouts arrondis, grille de 24 px, couleur `currentColor`. 22 px dans la barre d'onglets, 18–20 px dans les boutons.
- Toujours décoratives (`aria-hidden`) quand un libellé les accompagne ; sinon un `aria-label` sur le bouton.

## Composants

Button, StatusPill, StatTile, HourMeter, TaskRow, LogEntry, TabBar. Chaque composant est une classe CSS `gb-…` de `components/bundle.css`, alimentée par les tokens. Le logo (une ancre dont la barre est une clé mixte, sur une pastille `marine-fill`) est dans `assets/logo.svg`. Aucune icône n'est livrée.

## Utiliser le design system dans Rails

1. Copier `tokens.css` (généré par ce système) et `components/bundle.css` dans `app/assets/stylesheets/`, les charger dans le layout.
2. Charger Inter (400, 500, 600, 700) et JetBrains Mono (500, 700).
3. Poser le thème sur `<html>` : `data-theme="light"` ou `data-theme="dark"`. Sans préférence enregistrée, suivre `prefers-color-scheme` :

```erb
<html lang="fr" data-theme="<%= current_user&.theme.presence || "light" %>">
```

4. Un `ViewComponent` par composant, dans `app/components/gb/` (`Gb::TaskRowComponent`…), avec les mêmes classes `gb-…`. La correspondance entre le statut d'une tâche et la variante :

```ruby
module Gb
  class StatusPillComponent < ViewComponent::Base
    TONES = { "overdue" => :danger, "due_soon" => :warning, "upcoming" => :neutral }.freeze

    def initialize(status:, label:)
      @tone, @label = TONES.fetch(status.to_s), label
    end

    def call
      tag.span(@label, class: "gb-pill gb-pill--#{@tone}")
    end
  end
end
```

5. Un nouveau composant se crée d'abord dans `app/components/gb/`, avec ses styles dans `bundle.css` et une page d'aperçu ici.

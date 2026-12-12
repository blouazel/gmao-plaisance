Bouton à 44 px minimum de haut, en trois variantes : principal, secondaire et flottant.

- `gb-btn--primary` : l'action de l'écran (Relever les heures, Enregistrer). Fond `primary`, texte `on-primary`. En sombre, le fond devient bleu ciel.
- `gb-btn--secondary` : action de second plan. Fond `surface-raised`, bordure `line-strong`.
- `gb-btn--fab` : « + Intervention », posé en bas à droite au-dessus de la barre d'onglets (48 px).
- `gb-btn--icon` : bouton rond de 44 px, toujours avec un `aria-label`.

Libellés à l'infinitif ou à l'impératif, une action par bouton. Un seul bouton principal visible par écran.

Rails : `Gb::ButtonComponent.new(variant: :primary)`. Le consommateur fournit le libellé, le lien ou l'action `button_to`.
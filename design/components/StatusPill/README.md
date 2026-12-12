Badge arrondi qui dit où en est une tâche : en retard, échéance proche, à venir ou fait.

La couleur est toujours doublée d'un mot et d'un délai (« En retard · 6 j », « Dans 12 j ») : le statut ne repose jamais sur la couleur seule. Les teintes danger et warning diffèrent aussi en clarté.

| Statut Rails (`due_status`) | Variante | Texte |
| --- | --- | --- |
| `overdue` | `gb-pill--danger` | En retard · N j |
| `due_soon` | `gb-pill--warning` | Dans N j |
| `upcoming` | `gb-pill--neutral` | Date courte (15 mars) |
| tâche close | `gb-pill--success` | Fait |

Rails : `Gb::StatusPillComponent.new(status: task.due_status, label: ...)`.
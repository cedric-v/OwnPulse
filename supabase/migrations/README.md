# Migrations

Fichiers `<version>_<nom>.sql` à appliquer **dans l'ordre alphabétique** sur un projet existant
(`supabase db push` ou éditeur SQL). Les versions sont séquentielles (ordre historique du dépôt, pas des dates réelles).

- Un nouveau projet part de `../schema.sql` (déjà durci) : ne pas rejouer ces migrations dessus.
- Nouvelle migration : `supabase migration new <nom>`, puis garder les `GRANT` explicites à côté de chaque `CREATE TABLE`.

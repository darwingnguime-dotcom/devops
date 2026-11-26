# Pharmacie Santé Plus — CI/CD et observabilité

Application web statique de démonstration, packagée dans une image Docker et déployée sur Kubernetes par Jenkins. Prometheus collecte les métriques Nginx et Grafana fournit un tableau de bord prêt à l’emploi.

## Architecture

```text
Push Git (branche main)
        │ webhook
        ▼
     Jenkins ── vérifie → construit → publie l’image Docker Hub
        │                                      │
        └──────── déploie sur Kubernetes ◄─────┘
                           ├── Pharmacie Web (2 pods Nginx)
                           ├── Prometheus + Nginx Prometheus Exporter
                           └── Grafana (tableau Pharmacie - Observabilité)
```

## Prérequis

- Jenkins avec les plugins **Pipeline**, **Git**, **GitHub**, **GitHub Branch Source** et **Credentials Binding**.
- Un agent Jenkins avec Docker CLI/daemon et `kubectl`.
- Un cluster Kubernetes accessible depuis Jenkins et un dépôt Docker Hub public (pour que Kubernetes puisse télécharger l’image).
- Un dépôt Git avec cette application, et une branche de déploiement nommée `main`.

## Configuration Jenkins

1. Ajouter ces identifiants dans **Manage Jenkins → Credentials** :
   - `dockerhub` : identifiant/mot de passe ou jeton Docker Hub avec droit de publication.
   - `kubeconfig` : fichier kubeconfig autorisant le déploiement dans le cluster.
   - `grafana-admin-password` : secret Jenkins de type *Secret text*, avec un mot de passe Grafana fort.
2. Créer un job **Multibranch Pipeline** pointant sur le dépôt Git; Jenkins lira le `Jenkinsfile`.
3. Configurer le webhook GitHub vers `https://<jenkins>/github-webhook/` (événements *push*). Le plugin GitHub doit être installé.
4. Au lancement du job, définir `IMAGE_REPOSITORY` sur le dépôt Docker Hub complet, par exemple `docker.io/moncompte/pharmacie-sante-plus`. Donner également cette valeur par défaut dans les paramètres du job si souhaité.
5. Vérifier que le compte Kubernetes utilisé par `kubeconfig` peut créer les ressources dans le namespace `pharmacie`. Le job crée le namespace et le secret Grafana.

Les étapes de publication et de déploiement s’exécutent uniquement sur `main`. Les autres branches vérifient et construisent l’image sans la publier.

## Exécution locale

Construire et démarrer le site :

```sh
docker build -t pharmacie-sante-plus:local .
docker run --rm -p 8080:8080 pharmacie-sante-plus:local
```

Ouvrir <http://localhost:8080>. Le point de santé est disponible sur <http://localhost:8080/healthz>.

## Déploiement et supervision Kubernetes

Le pipeline applique les manifests `k8s/` et attend que le déploiement web soit prêt. Pour un déploiement manuel, fournissez d’abord le secret Grafana, puis appliquez les manifests :

```sh
kubectl apply -f k8s/namespace.yaml
kubectl create secret generic grafana-auth -n pharmacie \
  --from-literal=admin-user=admin \
  --from-literal=admin-password='<mot-de-passe-fort>'
kubectl apply -f k8s/monitoring.yaml
kubectl apply -f k8s/app.yaml
```

Pour ouvrir les interfaces depuis un poste ayant accès au cluster :

```sh
kubectl port-forward -n pharmacie service/pharmacie-web 8080:80
kubectl port-forward -n pharmacie service/prometheus 9090:9090
kubectl port-forward -n pharmacie service/grafana 3000:3000
```

Les commandes `port-forward` se lancent dans des terminaux distincts. Grafana est sur <http://localhost:3000> (utilisateur `admin`, mot de passe défini dans Jenkins). Le tableau **Pharmacie - Observabilité** affiche le débit des requêtes HTTP, les connexions Nginx actives et l’état de collecte Prometheus. Les données Prometheus et Grafana sont conservées dans des volumes `emptyDir` : elles sont perdues si les pods sont recréés.

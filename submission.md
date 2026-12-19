# Description de la remise

### Nom complet: 

### NIP: 

### Liste des codes et descriptions des fonctionnalités sélectionnées:

- (FA1) Sécuriser et encrypter les communications au travers de certificats SSL (HTTPS/TLS) ==> 10%
- (FA32) Intégration de monitoring des ressources physiques (CPU, Mémoire, ...) avec Prometheus ==> 5%
- (FA41) Intégration d'un système de Continuous Delivery avec ArgoCD ==> 15%

**Total des fonctionnalités avancées sélectionnées : 30%.**

### Directives nécessaires à la correction

#### 1. Prérequis techniques

Sous Windows, installer également Git pour Windows avec OpenSSL. Les commandes de déploiement utilisent PowerShell depuis la racine du projet. Dans la copie publique, compléter les champs personnels uniquement dans la version privée destinée à la remise.

La solution a été développée et validée dans un environnement Kubernetes local reposant sur les outils suivants :

- Docker Desktop avec conteneurs Linux et cgroups v2.
- Kind v0.33.0.
- Kubernetes v1.35.0.
- kubectl.
- HAProxy Kubernetes Ingress Controller.
- Prometheus v3.5.0.
- ArgoCD v3.3.0.

Le fichier `cluster.yaml` fourni dans le projet initial est utilisé sans modification.

Les ports 80, 81, 82, 443, 4431 et 4432 de la machine hôte doivent être disponibles avant la création du cluster.

#### 2. Création du cluster Kubernetes

Depuis la racine du projet, exécuter :

```bash
kind create cluster --config cluster.yaml --image kindest/node:v1.35.0
```

Vérifier la disponibilité des trois nœuds :

```bash
kubectl get nodes
```

Les trois nœuds attendus sont :

- kind-control-plane
- kind-worker
- kind-worker2

Ils doivent tous présenter le statut `Ready`.

#### 3. Images Docker

Les images des quatre microservices sont disponibles publiquement sur Docker Hub.

| Microservice | Image Docker                       |
| ------------ | ---------------------------------- |
| Frontend     | ntamen1977/frontend:submission     |
| API Gateway  | ntamen1977/api-gateway:submission  |
| Logic API    | ntamen1977/logic-api:submission    |
| Feedback API | ntamen1977/feedback-api:submission |

Aucune authentification Docker Hub ni reconstruction des images n'est normalement nécessaire pour la correction.

Les Dockerfiles adaptés pour résoudre les incompatibilités des anciennes images de base et dépendances sont disponibles dans le dossier `submission/`.

#### 4. Déploiement des ressources Kubernetes

Depuis la racine du projet, exécuter :

```powershell
.\deploy.ps1 -Context kind-kind
```

Cette commande permet de déployer les quatre microservices, leurs services Kubernetes, les volumes persistants, le contrôleur HAProxy, les Ingress, le certificat TLS et Prometheus.

Vérifier ensuite l'état des ressources :

```bash
kubectl get pods -o wide
kubectl get deployments
kubectl get statefulsets
kubectl get daemonsets
kubectl get services
kubectl get ingress
kubectl get pvc
```

La configuration applicative attendue est la suivante :

| Composant                  | Type de ressource | Réplicas |
| -------------------------- | ----------------- | -------: |
| Frontend                   | Deployment        |        1 |
| API Gateway                | Deployment        |        2 |
| Logic API                  | Deployment        |        2 |
| Feedback API               | StatefulSet       |        2 |
| HAProxy Ingress Controller | DaemonSet         |        3 |
| Prometheus                 | Deployment        |        1 |

Les services API Gateway, Logic API et Feedback API disposent de sondes HTTP de vivacité et de disponibilité sur la route `/health`.

Les services applicatifs utilisent des services internes de type ClusterIP. L'exposition externe de l'application est assurée par HAProxy Ingress Controller.

Le manifeste du contrôleur HAProxy a été généré à partir du chart Helm haproxytech/kubernetes-ingress, version 1.57.1. Helm n'est pas nécessaire pour appliquer le manifeste fourni.

#### 5. Accès à l'application Sentence Analyzer

L'application est accessible à l'adresse suivante :

https://localhost/

Les routes exposées sont :

| Méthode | Route           | Description                                |
| ------- | --------------- | ------------------------------------------ |
| GET     | /               | Interface web                              |
| POST    | /api/polarity   | Analyse de la polarité d'une phrase        |
| POST    | /api/feedback   | Enregistrement d'une rétroaction           |
| GET     | /admin/feedback | Consultation des rétroactions enregistrées |

L'Ingress administratif utilise une règle générique de réécriture du préfixe `/admin`, permettant l'ajout ultérieur de nouvelles routes administratives.

La route administrative ne nécessite pas d'authentification, conformément aux spécifications du travail pratique.

#### 6. FA1 — Sécurisation des communications HTTPS/TLS

Un certificat TLS autosigné a été généré pour le nom d'hôte `localhost` et l'adresse IP `127.0.0.1`.

Le script `deploy.ps1` crée le Secret si nécessaire, puis efface les fichiers temporaires. Pour renouveler le certificat et la clé, exécuter `.\deploy.ps1 -Context kind-kind -RotateTls -TlsOnly`. Récupérer ensuite le nouveau certificat public.

Les trois Ingress utilisent le Secret `sentence-analyzer-tls`.

Les requêtes HTTP sont redirigées vers HTTPS sur le port 443.

Le certificat étant autosigné, le navigateur peut afficher un avertissement de sécurité. Dans le cadre de cette démonstration locale, il est possible d'accepter temporairement ce certificat.

Pour récupérer le certificat public sous PowerShell :

```powershell
$cert = kubectl get secret sentence-analyzer-tls -o jsonpath='{.data.tls\.crt}'
[System.IO.File]::WriteAllBytes("$env:TEMP\sentence-analyzer.crt", [System.Convert]::FromBase64String($cert))
```

Tester l'accessibilité du frontend :

```powershell
curl.exe --cacert "$env:TEMP\sentence-analyzer.crt" -i https://localhost/
```

Résultat attendu : HTTP 200 OK.

Tester l'analyse de polarité sous PowerShell :

```powershell
curl.exe --% --cacert %TEMP%\sentence-analyzer.crt -X POST https://localhost/api/polarity -H "Content-Type: application/json" -d "{\"sentence\":\"I love this application\"}"
```

Résultat attendu :

```json
{ "sentence": "I love this application", "polarity": 0.5 }
```

Tester l'enregistrement d'une rétroaction :

```powershell
curl.exe --% --cacert %TEMP%\sentence-analyzer.crt -i -X POST https://localhost/api/feedback -H "Content-Type: application/json" -d "{\"sentence\":\"TP2 final validation\",\"polarity\":0.5,\"correct\":true}"
```

Résultat attendu : HTTP 201 Created.

Consulter les rétroactions enregistrées :

```powershell
curl.exe --cacert "$env:TEMP\sentence-analyzer.crt" -i https://localhost/admin/feedback
```

Résultat attendu : HTTP 200 OK et une liste JSON contenant les rétroactions enregistrées.

Les requêtes POST doivent être effectuées directement en HTTPS, car une redirection HTTP 302 peut entraîner une modification de la méthode HTTP selon le client utilisé.

#### 7. Persistance des données SQLite

La persistance des rétroactions repose sur un PersistentVolumeClaim nommé `feedback-pvc`.

Caractéristiques :

- StorageClass : standard.
- Capacité : 1 Gi.
- Mode d'accès : ReadWriteOnce.
- Répertoire de montage : `/usr/db`.
- Base de données : Feedback.db.

Les deux réplicas de Feedback API sont déployés au moyen d'un StatefulSet et utilisent le même volume persistant.

La stratégie OrderedReady permet un démarrage séquentiel des réplicas, notamment lors de l'initialisation de la base SQLite.

Pour vérifier la persistance, enregistrer une rétroaction, puis supprimer les deux Pods :

```bash
kubectl delete pod feedback-api-0 feedback-api-1
kubectl rollout status statefulset/feedback-api
```

Une fois les Pods recréés, consulter de nouveau :

https://localhost/admin/feedback

Les rétroactions précédemment enregistrées doivent être conservées.

Cette opération ne doit pas inclure la suppression du PVC.

#### 8. FA32 — Monitoring des ressources physiques avec Prometheus

Prometheus est déployé dans le namespace `default`.

Les manifestes associés sont :

- `submission/prometheus.yaml`
- `submission/prometheus-config.yaml`
- `submission/prometheus-rbac.yaml`
- `submission/prometheus-pvc.yaml`

Prometheus utilise la découverte automatique des nœuds Kubernetes et collecte les métriques cAdvisor au travers de l'API Kubernetes.

Les métriques collectées permettent notamment de surveiller la consommation CPU et mémoire des nœuds et des conteneurs.

Pour accéder à Prometheus :

```bash
kubectl port-forward svc/prometheus 9090:9090
```

Ouvrir ensuite :

http://localhost:9090

La page des cibles de collecte est disponible à l'adresse :

http://localhost:9090/targets

Les quatre cibles suivantes doivent présenter le statut UP :

- Prometheus.
- kind-control-plane.
- kind-worker.
- kind-worker2.

**Consommation CPU par Pod, exprimée en cœurs CPU :**

```promql
sum by (namespace, pod) (
  rate(container_cpu_usage_seconds_total{
    job="kubernetes-cadvisor",
    namespace="default",
    container!="",
    container!="POD"
  }[2m])
)
```

**Consommation mémoire par Pod, exprimée en Mio :**

```promql
sum by (namespace, pod) (
  container_memory_working_set_bytes{
    job="kubernetes-cadvisor",
    namespace="default",
    container!="",
    container!="POD"
  }
) / 1024 / 1024
```

**Consommation CPU par nœud, exprimée en pourcentage d'un cœur CPU :**

```promql
100 * rate(container_cpu_usage_seconds_total{
  job="kubernetes-cadvisor",
  id="/"
}[2m])
```

**Consommation mémoire par nœud, exprimée en Mio :**

```promql
container_memory_working_set_bytes{
  job="kubernetes-cadvisor",
  id="/"
} / 1024 / 1024
```

Les métriques sont collectées toutes les 15 secondes.

Prometheus utilise un PVC de 2 Gi pour conserver ses données historiques. La rétention est configurée à sept jours, avec une limite de taille de 1 GB pour les blocs TSDB.

La conservation des métriques historiques après recréation du Pod Prometheus a été testée avec succès.

#### 9. FA41 — Continuous Delivery avec ArgoCD

**9.1. Installation d'ArgoCD**

Les ressources ArgoCD sont regroupées dans le sous-répertoire `submission/argocd/`.

Une installation distincte est nécessaire afin de respecter l'ordre de création du namespace, des CRD et de la ressource Application.

Exécuter :

```bash
kubectl apply -f ./submission/argocd/namespace.yaml
kubectl apply --server-side -n argocd -f ./submission/argocd/install.yaml
```

Attendre la disponibilité des CRD :

```bash
kubectl wait --for=condition=Established crd/applications.argoproj.io --timeout=120s
```

Vérifier l'état des Pods :

```bash
kubectl get pods -n argocd
```

Dans l'environnement de réalisation, à la suite d'un incident de saturation du disque Docker, les composants Redis et Repo Server ont dû être repositionnés sur le nœud `kind-worker2`.

Si le même problème survient, le correctif fourni peut être appliqué :

```bash
kubectl patch deployment argocd-redis -n argocd --type=merge --patch-file ./submission/argocd/worker-placement-patch.yaml.txt

kubectl patch deployment argocd-repo-server -n argocd --type=merge --patch-file ./submission/argocd/worker-placement-patch.yaml.txt
```

Ce correctif suppose que le nœud `kind-worker2` existe.

Vérifier ensuite la disponibilité des composants ArgoCD :

```bash
kubectl get pods -n argocd
```

Les sept Pods ArgoCD doivent être opérationnels.

**9.2. Accès à l'interface ArgoCD**

Exécuter :

```bash
kubectl port-forward svc/argocd-server -n argocd 8082:443
```

Ouvrir :

https://localhost:8082

Utilisateur initial : `admin`.

Sous PowerShell, récupérer le mot de passe initial :

```powershell
[System.Text.Encoding]::UTF8.GetString(
    [System.Convert]::FromBase64String(
        (kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath='{.data.password}')
    )
)
```

**9.3. Configuration du dépôt GitOps**

Un dépôt GitHub indépendant a été créé pour gérer les manifestes applicatifs selon l'approche GitOps.

Adresse du dépôt :

`git@github.com:ntamen1977/glo-7008-tp2-gitops.git`

Branche : `main`.

Chemin : `.`.

Le dépôt contient exclusivement les cinq manifestes applicatifs suivants :

- api-gateway.yaml
- feedback-api.yaml
- feedback-pvc.yaml
- frontend.yaml
- logic-api.yaml

Le dépôt GitOps est volontairement privé afin de protéger le travail académique.

Le correcteur devra disposer d'une autorisation d'accès accordée par le propriétaire du dépôt pour reproduire la synchronisation distante.

L'authentification utilisée dans l'environnement de réalisation repose sur une clé SSH de déploiement GitHub en lecture seule.

Dans l'interface ArgoCD :

- Accéder à Settings, puis Repositories.
- Sélectionner Connect Repo via SSH.
- Sélectionner le projet `default`.
- Renseigner l'adresse SSH du dépôt.
- Configurer une clé SSH autorisée pour ce dépôt.
- Vérifier que la connexion est réussie.

Aucune clé SSH privée ni aucun jeton GitHub personnel n'est fourni dans cette remise.

Les cinq manifestes sont également disponibles localement dans le dossier `submission/`, indépendamment de l'accès au dépôt GitHub.

**9.4. Déploiement de l'application ArgoCD**

Une fois l'accès au dépôt configuré, exécuter :

```bash
kubectl apply -f ./submission/argocd/application.yaml
```

Vérifier :

```bash
kubectl get applications -n argocd
```

Résultat attendu :

```text
NAME                SYNC STATUS   HEALTH STATUS
sentence-analyzer   Synced        Healthy
```

L'application ArgoCD est configurée avec :

- Synchronisation automatique activée.
- Self-healing activé.
- Prune automatique désactivé.
- Namespace de destination : default.
- Cluster de destination : cluster Kubernetes local.

La suppression automatique des ressources est désactivée par précaution afin de limiter les risques de suppression involontaire des ressources persistantes.

**9.5. Validation du Continuous Delivery**

Le fonctionnement de la synchronisation automatique a été validé par trois commits successifs dans le dépôt GitOps :

| Commit  | Description                                             |
| ------- | ------------------------------------------------------- |
| 66789c9 | Déploiement initial des manifestes applicatifs          |
| 4f99ea1 | Modification du nombre de réplicas du frontend de 1 à 2 |
| 91fa487 | Rétablissement du nombre de réplicas du frontend à 1    |

Après chaque modification du dépôt GitHub, ArgoCD a automatiquement réconcilié l'état du Deployment frontend avec l'état souhaité, sans synchronisation manuelle.

Le mécanisme de self-healing a également été testé en modifiant directement le nombre de réplicas du frontend dans Kubernetes :

```bash
kubectl scale deployment frontend --replicas=3
```

ArgoCD a rétabli la configuration définie dans GitHub, soit un seul réplica.

Le statut attendu de l'application est Synced et Healthy.

### Commentaires généraux:

#### 1. Choix techniques

La solution privilégie une architecture Kubernetes composée de ressources déclaratives, avec une séparation entre les microservices, le routage externe, la persistance, le monitoring et le Continuous Delivery.

Les images Docker sont hébergées dans un registre public afin de simplifier le déploiement.

Le contrôleur HAProxy est déployé sous forme de DaemonSet sur les trois nœuds du cluster.

Les services applicatifs restent internes au cluster et les accès externes passent par les Ingress.

Les manifestes nécessaires à la solution sont regroupés dans le dossier `submission/`.

#### 2. Adaptations techniques réalisées

Certaines images Docker de base et dépendances du projet initial présentaient des incompatibilités avec l'environnement actuel.

Les adaptations suivantes ont été réalisées dans des Dockerfiles distincts placés dans `submission/` :

- Remplacement de l'ancienne image Java OpenJDK par Eclipse Temurin 8 pour API Gateway.
- Utilisation d'images Microsoft Container Registry compatibles avec .NET Core 2.1 pour Feedback API.
- Correction de la compatibilité entre Flask et Werkzeug pour Logic API.
- Installation des ressources linguistiques NLTK nécessaires à l'analyse de polarité.

Les images résultantes ont été construites, publiées sur Docker Hub et testées.

#### 3. Résultats de validation

La validation initiale a été réalisée le 25 novembre 2026.

| Test                                                  | Résultat                             |
| ----------------------------------------------------- | ------------------------------------ |
| Validation serveur des manifestes principaux          | 27 ressources acceptées              |
| État opérationnel du cluster                          | 31 Pods Running et Ready             |
| Accès HTTPS au frontend                               | HTTP 200 OK                          |
| Analyse de polarité                                   | 0.5 pour « I love this application » |
| Enregistrement d'une rétroaction                      | HTTP 201 Created                     |
| Consultation administrative                           | HTTP 200 OK                          |
| Persistance SQLite après recréation des Pods          | Validée                              |
| Conservation des données après redémarrage du cluster | 7 rétroactions présentes             |
| Collecte Prometheus                                   | 4 cibles sur 4 UP                    |
| Persistance des métriques Prometheus                  | Validée                              |
| Synchronisation automatique ArgoCD                    | Validée                              |
| Self-healing ArgoCD                                   | Validé                               |
| État final ArgoCD                                     | Synced et Healthy                    |

Les fonctionnalités de base et les trois fonctionnalités avancées sélectionnées ont été testées avec succès dans l'environnement de réalisation.

#### 4. Limites et précautions

- Le certificat TLS est autosigné et réservé à une démonstration locale. Chaque installation génère sa propre clé.
- Le chiffrement TLS est assuré entre les clients externes et HAProxy. Les communications internes entre les microservices utilisent HTTP.
- Le stockage SQLite repose sur un volume local partagé. Les deux réplicas Feedback API sont donc placés sur le même nœud. Cette configuration ne garantit pas la disponibilité des données en cas de perte de ce nœud.
- L'accès à l'API Kubernetes par Prometheus utilise des autorisations RBAC permettant notamment l'accès au proxy des nœuds.
- Les versions historiques de certaines technologies applicatives ont été conservées pour respecter la compatibilité avec le projet initial. Une mise à niveau serait nécessaire dans un contexte de production.
- Le dépôt GitOps demeure privé. Une autorisation supplémentaire est nécessaire pour reproduire la synchronisation distante avec ArgoCD.
- Le 18 décembre 2026, le conteneur copyutil échouait lorsque le lien argocd-cmp-server existait déjà. Le manifeste utilise désormais ln -sf. Après redéploiement du Repo Server et actualisation, Argo CD a retrouvé le statut Synced et Healthy.
- Le 18 décembre 2026, un deuxième cluster Kind vierge a accepté la création des 27 ressources principales, dont le Secret généré localement. Docker a cessé de répondre pendant le démarrage des pods. La validation de bout en bout sur cluster vierge reste à effectuer. Pour ce test, utiliser un moteur Docker distinct ou procéder sans autre cluster actif.

#### 5. Conclusion

Ce travail pratique a permis de mettre en œuvre le déploiement d'une application composée de plusieurs microservices dans un environnement Kubernetes, en intégrant la réplication, les sondes de santé, le routage Ingress et la persistance des données.

Les fonctionnalités avancées HTTPS/TLS, Prometheus et ArgoCD complètent cette architecture en apportant respectivement la sécurisation des accès externes, le monitoring des ressources physiques et l'automatisation du déploiement selon les principes GitOps.

Les fonctionnalités avancées sélectionnées représentent un total de 30% du barème prévu dans l'énoncé.

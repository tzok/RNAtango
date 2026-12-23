FROM maven:3.10.2-eclipse-temurin-27

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip nodejs npm \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/rnatango

# Keep resolution off Maven Central's rate-limited path (see maven-settings.xml).
COPY maven-settings.xml /root/.m2/settings.xml

# Layer 1: Python dependencies (rarely change)
COPY requirements.txt .
RUN pip3 install --no-cache-dir --break-system-packages -r requirements.txt

# Layer 2: Maven dependencies (rarely change)
# mcq4structures is resolved from JitPack as a normal dependency (see engine/pom.xml).
COPY engine/pom.xml engine/
RUN mvn dependency:go-offline -f engine/pom.xml

# Layer 3: Node.js dependencies (rarely change)
COPY rnatango-frontend/package*.json rnatango-frontend/
RUN cd rnatango-frontend && npm ci

# Layer 4: Application source code (changes frequently)
COPY . .

# Layer 5: Build frontend
RUN cd rnatango-frontend \
    && npm run build \
    && mkdir -p /opt/rnatango/frontend \
    && cp -r out/* /opt/rnatango/frontend/

# Layer 6: Build backend (tests included)
RUN cd engine && mvn package

CMD ["sh", "-c", "mkdir -p /shared/frontend && cp -r /opt/rnatango/frontend/* /shared/frontend/ && exec java -jar /opt/rnatango/engine/target/rnatango-engine-1.0.1-RELEASE.jar"]
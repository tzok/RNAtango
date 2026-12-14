FROM maven:3.10.0-eclipse-temurin-27

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip nodejs npm \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/rnatango

# Keep resolution off Maven Central's rate-limited path (see maven-settings.xml).
COPY maven-settings.xml /root/.m2/settings.xml

# Layer 1: Python dependencies (rarely change)
COPY requirements.txt .
RUN pip3 install --no-cache-dir --break-system-packages -r requirements.txt

# Layer 2: Build external dependencies from pinned tarballs (rarely change)
# -proc:full is required on JDK 23+, which disables implicit annotation processing
ADD https://github.com/tzok/mcq4structures/archive/refs/tags/1.8.5.tar.gz /tmp/
RUN tar xzf /tmp/1.8.5.tar.gz -C /tmp \
    && mvn -f /tmp/mcq4structures-1.8.5/pom.xml install -DskipTests -q -Dmaven.compiler.proc=full \
    && rm /tmp/1.8.5.tar.gz

# Layer 3: Maven dependencies (rarely change)
COPY engine/pom.xml engine/
RUN mvn dependency:go-offline -f engine/pom.xml

# Layer 4: Node.js dependencies (rarely change)
COPY rnatango-frontend/package*.json rnatango-frontend/
RUN cd rnatango-frontend && npm ci

# Layer 5: Application source code (changes frequently)
COPY . .

# Layer 6: Build frontend
RUN cd rnatango-frontend \
    && npm run build \
    && mkdir -p /opt/rnatango/frontend \
    && cp -r out/* /opt/rnatango/frontend/

# Layer 7: Build backend (tests included)
RUN cd engine && mvn package

CMD ["sh", "-c", "mkdir -p /shared/frontend && cp -r /opt/rnatango/frontend/* /shared/frontend/ && exec java -jar /opt/rnatango/engine/target/rnatango-engine-1.0.1-RELEASE.jar"]
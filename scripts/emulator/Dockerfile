# Imagen local del AWS Emulator oficial (sin imagen prebuilt publicada).
# Fuente: https://docs.aws.amazon.com/emulator/latest/userguide/getting-started-docker.html
# La base va fijada por digest (tag 2023-minimal resuelto el 2026-12-08).
# El RPM se toma del canal LTS: no hay ruta publica versionada (probado 2026-12-12, HTTP 403).
# setup-entorno.ps1 verifica tras el build que la version real sea la esperada.
FROM public.ecr.aws/amazonlinux/amazonlinux:2023-minimal@sha256:2e4204014461fc46abcd28b6d2bf6e90ede7b4bd43b83d4a43b5bf8a55abc2b2
ADD https://downloads.aws.com/aws-emulator/packages/aws-emulator/LTS/latest/aws-emulator-x86_64.rpm /tmp/aws-emulator.rpm
RUN rpm -i /tmp/aws-emulator.rpm && rm /tmp/aws-emulator.rpm \
    && mkdir -p /home/emulator && chown 1000 /home/emulator
USER 1000
ENV HOME=/home/emulator EMULATOR_BIND_ADDRESS=0.0.0.0
ENTRYPOINT ["aws-emulator"]

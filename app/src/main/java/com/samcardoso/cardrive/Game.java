package com.samcardoso.cardrive;

import java.util.ArrayList;
import java.util.List;
import java.util.Random;

/** Regras do jogo: cidade, carro e missões. Não depende do Android. */
public class Game {
    public static final int BLOCKS = 9;
    public static final float CELL = 44f;          // quarteirão + rua
    public static final float ROAD = 14f;
    public static final float SIZE = BLOCKS * CELL + ROAD;
    public static final float CAR_RADIUS = 1.6f;

    public static final int DELIVERY = 0, RACE = 1, COLLECT = 2;

    public static class Building {
        public float x, z, w, d, h;                // centro, largura, profundidade, altura
        public int color;
        public boolean park;
    }

    public static class Point {
        public final float x, z;
        Point(float x, float z) { this.x = x; this.z = z; }
    }

    public final List<Building> buildings = new ArrayList<>();
    public final List<Point> coins = new ArrayList<>();

    public float x = ROAD / 2, z = ROAD / 2 + 6, heading = 0, speed = 0;
    public volatile boolean left, right, gas, brake;

    public int money, completed;
    public int missionType;
    public boolean packageLoaded;
    public float timeLeft;                         // 0 = sem limite
    public Point target;
    public String message = "";
    public float messageTime;

    private final Random random;

    public Game(long seed, int money, int completed) {
        this.random = new Random(seed);
        this.money = money;
        this.completed = completed;
        buildCity();
        startMission();
    }

    private void buildCity() {
        Random city = new Random(7);               // mesma cidade em todas as partidas
        int[] palette = {0xC8553D, 0x4F7CAC, 0xD9A441, 0x8E7DBE, 0x6A9C78, 0xB0B7C3};
        for (int i = 0; i < BLOCKS; i++) {
            for (int j = 0; j < BLOCKS; j++) {
                Building b = new Building();
                float side = CELL - ROAD - 4f;
                b.x = ROAD + i * CELL + (CELL - ROAD) / 2;
                b.z = ROAD + j * CELL + (CELL - ROAD) / 2;
                b.park = city.nextInt(7) == 0;
                b.w = side - city.nextInt(6);
                b.d = side - city.nextInt(6);
                b.h = b.park ? 0.3f : 8 + city.nextInt(30);
                b.color = b.park ? 0x3E8E41 : palette[city.nextInt(palette.length)];
                buildings.add(b);
            }
        }
    }

    /** Ponto sorteado no meio de uma rua, longe do carro. */
    private Point randomRoadPoint() {
        while (true) {
            float road = ROAD / 2 + random.nextInt(BLOCKS + 1) * CELL;
            float along = ROAD / 2 + random.nextFloat() * (SIZE - ROAD);
            Point p = random.nextBoolean() ? new Point(road, along) : new Point(along, road);
            if (distance(p) > CELL * 2) return p;
        }
    }

    public float distance(Point p) {
        return (float) Math.hypot(p.x - x, p.z - z);
    }

    public void startMission() {
        missionType = completed % 3;
        packageLoaded = false;
        coins.clear();
        timeLeft = 0;
        if (missionType == COLLECT) {
            for (int i = 0; i < 5; i++) coins.add(randomRoadPoint());
            target = coins.get(0);
            timeLeft = 150;
        } else {
            target = randomRoadPoint();
            if (missionType == RACE) {
                float manhattan = Math.abs(target.x - x) + Math.abs(target.z - z);
                timeLeft = 12 + manhattan / 14f;
            }
        }
    }

    public String missionText() {
        switch (missionType) {
            case DELIVERY:
                return packageLoaded ? "Entrega: leve o pacote ao destino" : "Entrega: busque o pacote";
            case RACE:
                return "Corrida: chegue antes do tempo acabar";
            default:
                return "Coleta: faltam " + coins.size() + " moedas";
        }
    }

    private void say(String text) {
        message = text;
        messageTime = 2.5f;
    }

    private void reward(int value) {
        money += value;
        completed++;
        say("Missão concluída! +R$ " + value);
        startMission();
    }

    public void update(float dt) {
        if (messageTime > 0) messageTime -= dt;

        if (gas) speed += 18f * dt;
        if (brake) speed -= 30f * dt;
        if (!gas && !brake) speed -= Math.signum(speed) * Math.min(Math.abs(speed), 7f * dt);
        speed = Math.max(-10f, Math.min(34f, speed));

        float steer = (left ? 1 : 0) - (right ? 1 : 0);
        float grip = Math.min(1f, Math.abs(speed) / 8f);
        heading += steer * 2.1f * grip * Math.signum(speed) * dt;

        float nx = x + (float) Math.sin(heading) * speed * dt;
        float nz = z + (float) Math.cos(heading) * speed * dt;
        if (blocked(nx, nz)) {
            speed = -speed * 0.25f;                // batida: pequeno rebote
        } else {
            x = nx;
            z = nz;
        }

        updateMission(dt);
    }

    public boolean blocked(float px, float pz) {
        if (px < CAR_RADIUS || pz < CAR_RADIUS || px > SIZE - CAR_RADIUS || pz > SIZE - CAR_RADIUS) return true;
        for (Building b : buildings) {
            if (b.park) continue;
            float dx = px - Math.max(b.x - b.w / 2, Math.min(px, b.x + b.w / 2));
            float dz = pz - Math.max(b.z - b.d / 2, Math.min(pz, b.z + b.d / 2));
            if (dx * dx + dz * dz < CAR_RADIUS * CAR_RADIUS) return true;
        }
        return false;
    }

    private void updateMission(float dt) {
        if (timeLeft > 0) {
            timeLeft -= dt;
            if (timeLeft <= 0) {
                say("Tempo esgotado! Tente de novo");
                startMission();
                return;
            }
        }
        if (missionType == COLLECT) {
            for (int i = coins.size() - 1; i >= 0; i--) {
                if (distance(coins.get(i)) < 4f) coins.remove(i);
            }
            if (coins.isEmpty()) {
                reward(300);
                return;
            }
            target = coins.get(0);                 // a seta aponta para a moeda mais próxima
            for (Point p : coins) if (distance(p) < distance(target)) target = p;
        } else if (distance(target) < 5f) {
            if (missionType == RACE) {
                reward(200);
            } else if (!packageLoaded) {
                packageLoaded = true;
                say("Pacote recolhido");
                target = randomRoadPoint();
            } else {
                reward(150);
            }
        }
    }
}

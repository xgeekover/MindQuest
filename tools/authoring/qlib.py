"""문항 작성 도우미. 각 q_*.py가 import 해서 content/questions/<facility>.json 과 codex 조각을 만든다.

규칙
- choice: 첫 번째 보기를 정답으로 적는다(실행 시 보기 순서를 섞는다).
- 모든 문항은 힌트 2개와 해설을 가진다.
"""
import json, os

BANDS = {1: "1~2학년군", 2: "3~4학년군", 3: "5~6학년군"}


class Bank:
    def __init__(self, facility, subject):
        self.facility = facility
        self.subject = subject
        self.questions = []
        self.codex = []
        self._counter = {}

    def _id(self, topic):
        n = self._counter.get(topic, 0) + 1
        self._counter[topic] = n
        return "%s_%02d" % (topic, n)

    def _basis(self, topic, area):
        band = int(topic[1])
        subject = self.subject[band] if isinstance(self.subject, dict) else self.subject
        return " · ".join(x for x in (subject, area, BANDS[band]) if x)

    def retag(self, topic, area):
        """이미 만든 주제 문항들의 교육과정 영역 이름을 바꾼다."""
        for q in self.questions:
            if q["topic"] == topic:
                q["basis"] = self._basis(topic, area)

    def _base(self, topic, d, qtype, prompt, hints, expl, area):
        assert len(hints) >= 1, topic
        return {"id": self._id(topic), "topic": topic, "difficulty": d, "type": qtype, "prompt": prompt,
                "hints": list(hints), "explanation": expl, "basis": self._basis(topic, area)}

    def C(self, topic, d, prompt, choices, h1, h2, expl, area=""):
        q = self._base(topic, d, "choice", prompt, [h1, h2], expl, area)
        assert len(set(choices)) == len(choices), (topic, prompt)
        choices = list(choices)
        if int(topic[1]) == 1 and len(choices) > 3:
            choices = choices[:3]  # 1~2학년군은 보기 3개로 제한(정답은 항상 첫 보기)
        q["choices"] = choices
        q["answer"] = 0
        self.questions.append(q)

    def OX(self, topic, d, prompt, ans, h1, h2, expl, area=""):
        q = self._base(topic, d, "ox", prompt, [h1, h2], expl, area)
        assert ans in ("O", "X")
        q["answer"] = ans
        self.questions.append(q)

    def N(self, topic, d, prompt, ans, h1, h2, expl, unit="", area=""):
        q = self._base(topic, d, "number", prompt, [h1, h2], expl, area)
        q["answer"] = ans
        if unit:
            q["unit"] = unit
        self.questions.append(q)

    def TX(self, topic, d, prompt, accepted, h1, h2, expl, area=""):
        q = self._base(topic, d, "text", prompt, [h1, h2], expl, area)
        q["answer"] = list(accepted)
        self.questions.append(q)

    def ORD(self, topic, d, prompt, ordered, h1, h2, expl, area=""):
        q = self._base(topic, d, "order", prompt, [h1, h2], expl, area)
        q["answer"] = list(ordered)
        self.questions.append(q)

    def M(self, topic, d, prompt, pairs, h1, h2, expl, area=""):
        q = self._base(topic, d, "match", prompt, [h1, h2], expl, area)
        q["answer"] = [list(p) for p in pairs]
        self.questions.append(q)

    def CX(self, topic, title, body):
        self.codex.append({"id": "cx_" + topic, "topic": topic, "facility": self.facility, "title": title, "body": body})

    def apply_review_fixes(self):
        """2.0.0 검수 고칠 안(review_fixes_2_0_0.json)을 id별로 덮어쓴다."""
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "review_fixes_2_0_0.json")
        if not os.path.exists(path):
            return
        with open(path, encoding="utf-8") as f:
            fixes = json.load(f)["fixes"]
        for q in self.questions:
            q.update(fixes.get(q["id"], {}))

    def write(self, root):
        self.apply_review_fixes()
        qdir = os.path.join(root, "content", "questions")
        os.makedirs(qdir, exist_ok=True)
        with open(os.path.join(qdir, self.facility + ".json"), "w", encoding="utf-8") as f:
            json.dump({"facility": self.facility, "questions": self.questions}, f, ensure_ascii=False, indent=1)
            f.write("\n")
        cdir = os.path.join(root, "tools", "authoring", "_codex")
        os.makedirs(cdir, exist_ok=True)
        with open(os.path.join(cdir, self.facility + ".json"), "w", encoding="utf-8") as f:
            json.dump(self.codex, f, ensure_ascii=False, indent=1)
        print(self.facility, len(self.questions), "questions,", len(self.codex), "codex")

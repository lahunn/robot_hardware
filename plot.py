import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns
import matplotlib as mpl

# 设置字体和seaborn科研配色
mpl.rcParams['font.family'] = 'Times New Roman'
mpl.rcParams['axes.unicode_minus'] = False
sns.set_theme(style="whitegrid", palette="colorblind")

# 读取数据
df = pd.read_excel('cdu_cycles.xls')

# 生成原始周期数据（每个周期出现count次）
cycles_raw = []
for c, n in zip(df['Cycles'], df['Count']):
	cycles_raw.extend([c]*n)

# 设置bin宽度为15
min_cycle = min(cycles_raw)
max_cycle = max(cycles_raw)
bin_width = 15
bins = range(min_cycle, max_cycle + bin_width, bin_width)

plt.figure(figsize=(8,5))
sns.histplot(cycles_raw, bins=bins, kde=False, color=sns.color_palette()[0])
plt.xlabel('Cycles', fontsize=14)
plt.ylabel('Count', fontsize=14)
plt.title('CDU Execution Cycle Distribution', fontsize=16)
plt.tight_layout()
plt.savefig('cdu_cycles_hist.pdf', format='pdf', bbox_inches='tight')
plt.show()